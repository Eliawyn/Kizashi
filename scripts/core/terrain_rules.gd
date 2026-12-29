extends RefCounted
## Résolveur de terrain partagé. Une action fige l'empreinte, puis applique les réactions.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const Rules := preload("res://scripts/core/combat_rules.gd")
const Status := preload("res://scripts/core/status_rules.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")

const TREE: StringName = &"arbre"


static func tree_at(s: CombatState, cell: Vector2i) -> Dictionary:
	if s.obstacles.has(cell) and StringName(str(s.obstacles[cell].get("kind", ""))) == TREE:
		return s.obstacles[cell]
	return {}


static func tree_count(s: CombatState) -> int:
	var n: int = 0
	for cell: Vector2i in s.obstacles:
		if StringName(str(s.obstacles[cell].get("kind", ""))) == TREE:
			n += 1
	return n


static func hurt_tree(s: CombatState, cell: Vector2i, amount: int, events: Array[Dictionary]) -> void:
	var tree: Dictionary = tree_at(s, cell)
	if tree.is_empty() or amount <= 0:
		return
	tree["hp"] = maxi(0, int(tree.get("hp", 0)) - amount)
	events.append({"type": &"tree", "cell": cell, "hp": tree["hp"]})
	if int(tree["hp"]) <= 0:
		s.obstacles.erase(cell)
		events.append({"type": &"tree_fall", "cell": cell})


static func apply_element(s: CombatState, cell: Vector2i, element: StringName, source: int,
		allow_place: bool, events: Array[Dictionary], created: Array) -> String:
	if not IsoGrid.in_grid(cell):
		return "hors grille"
	if s.obstacles.has(cell) and bool(s.obstacles[cell]["blocks_move"]) and tree_at(s, cell).is_empty():
		return "rocher"
	var occupant: UnitState = s.unit_at(cell)
	if element == CombatState.WATER and occupant != null:
		Status.extinguish(occupant, events)
	var present: StringName = s.terrain.get(cell, &"")
	if present == CombatState.STEAM:
		return "vapeur"
	if element == &"terre":
		return _earth(s, cell, source, events, created)
	if present == element:
		return ""
	if present == &"":
		if allow_place and occupant == null and tree_at(s, cell).is_empty():
			s.terrain[cell] = element
			events.append({"type": &"ground", "cell": cell, "kind": element, "source": source})
		return ""
	var opposite: bool = (present == CombatState.FIRE and element == CombatState.WATER) \
		or (present == CombatState.WATER and element == CombatState.FIRE)
	if opposite:
		s.terrain[cell] = CombatState.STEAM
		s.steam_linger[cell] = 1 if s.phase == CombatState.PLAYER else 2
		events.append({"type": &"ground", "cell": cell, "kind": CombatState.STEAM, "source": source})
		if source == CombatState.HERO_ID:
			_armor_steam(s, events)
		return ""
	return ""


static func can_grow(s: CombatState, cell: Vector2i, created: Array) -> String:
	if s.terrain.get(cell) != CombatState.WATER:
		return "pas de flaque"
	if s.unit_at(cell) != null:
		return "flaque occupée"
	if not tree_at(s, cell).is_empty() or s.obstacles.has(cell):
		return "case occupée"
	if tree_count(s) + created.size() >= regles.tree_limit:
		return "plafond d'arbres"
	if created.size() >= regles.tree_per_action:
		return "deux créations par action"
	if _would_trap(s, cell):
		return "dernière sortie"
	if _blocks_wave(s, cell):
		return "case de renfort"
	return ""


static func expire_steam(s: CombatState, events: Array[Dictionary]) -> void:
	var gone: Array[Vector2i] = []
	for cell: Vector2i in s.terrain.keys():
		if s.terrain[cell] != CombatState.STEAM:
			continue
		var left: int = int(s.steam_linger.get(cell, 1)) - 1
		if left <= 0:
			gone.append(cell)
		else:
			s.steam_linger[cell] = left
	for cell: Vector2i in gone:
		s.terrain.erase(cell)
		s.steam_linger.erase(cell)
		events.append({"type": &"ground", "cell": cell, "kind": &""})


static func _earth(s: CombatState, cell: Vector2i, source: int, events: Array[Dictionary],
		created: Array) -> String:
	if s.terrain.get(cell) != CombatState.WATER:
		return ""
	if s.unit_at(cell) != null:
		return "flaque occupée"
	var reason: String = can_grow(s, cell, created)
	if reason != "":
		events.append({"type": &"tree_refuse", "cell": cell, "reason": reason})
		return reason
	var hp: int = regles.tree_hp + (3 if source == CombatState.HERO_ID and s.bonus_of("t1") > 0 else 0)
	s.terrain.erase(cell)
	s.obstacles[cell] = {
		"kind": TREE, "blocks_move": true, "blocks_sight": true, "destructible": true,
		"hp": hp, "hp_max": hp,
	}
	created.append(cell)
	events.append({"type": &"tree_grow", "cell": cell, "hp": hp, "source": source})
	if source == CombatState.HERO_ID:
		_armor_tree(s, events)
	return ""


static func _armor_steam(s: CombatState, events: Array[Dictionary]) -> void:
	if s.bonus_of("a1") <= 0 or s.flag("a1_steam") > 0:
		return
	_gain_armor(s, 3, events)
	s.set_flag("a1_steam", 1)
	if s.bonus_of("s4") > 0 and s.flag("s4") == 0:
		Rules.set_shield(s.hero(), s.hero().shield + 6, -2, events)
		s.set_flag("s4", 1)


static func _armor_tree(s: CombatState, events: Array[Dictionary]) -> void:
	if s.bonus_of("a1") <= 0:
		return
	if s.flag("a1_tree") == 0:
		_gain_armor(s, 4, events)
		s.set_flag("a1_tree", 1)
	if s.bonus_of("a3") > 0 and s.flag("a3") == 0:
		_gain_armor(s, 2, events)
		s.set_flag("a3", 1)


static func _gain_armor(s: CombatState, amount: int, events: Array[Dictionary]) -> void:
	var hero: UnitState = s.hero()
	var cap: int = regles.armor_cap_plus if s.bonus_of("a2") > 0 else regles.armor_cap
	hero.armor = mini(cap, hero.armor + amount)
	events.append({"type": &"armor", "unit": hero.id, "value": hero.armor})


static func _would_trap(s: CombatState, cell: Vector2i) -> bool:
	var copy_obs: Dictionary = s.obstacles.duplicate(true)
	copy_obs[cell] = {"blocks_move": true}
	for u: UnitState in s.units:
		if u.hp <= 0:
			continue
		var open: int = 0
		for dir: Vector2i in Rules.DIRECTIONS:
			var next: Vector2i = u.cell + dir
			if not IsoGrid.in_grid(next):
				continue
			if copy_obs.has(next) and bool(copy_obs[next].get("blocks_move", false)):
				continue
			if s.unit_at(next) != null and next != cell:
				continue
			open += 1
		if open == 0:
			return true
	return false


static func _blocks_wave(s: CombatState, cell: Vector2i) -> bool:
	if s.waves.is_empty() and not s.wave_waiting:
		return false
	var free: int = 0
	for start: Vector2i in s.pending_cells:
		if start == cell:
			continue
		if s.unit_at(start) != null:
			continue
		if s.obstacles.has(start) and bool(s.obstacles[start]["blocks_move"]):
			continue
		free += 1
	var need: int = 0
	if not s.waves.is_empty():
		need = (s.waves[0]["units"] as Array).size()
	return free < need
