extends RefCounted
## État complet et sérialisable d'un combat. Aucune règle ici, seulement des données.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")

const PLAYER: StringName = &"joueur"
const VICTORY: StringName = &"victoire"
const DEFEAT: StringName = &"defaite"

const FIRE: StringName = &"feu"
const WATER: StringName = &"eau"
const STEAM: StringName = &"vapeur"

const HERO_ID: int = 0
const GUARDIAN: StringName = &"gardien"
const BONUSES: Array[String] = ["ember_damage", "wave_range", "staff_damage"]

var scenario: StringName = &""
var phase: StringName = PLAYER
var turn: int = 1
var ap: int = 3
var ap_max: int = 3
var used_spells: Array[StringName] = []
var units: Array[UnitState] = []
## Vector2i -> StringName. Une case porte au plus un élément.
var terrain: Dictionary = {}
## Vector2i -> {kind, blocks_move, blocks_sight, destructible}
var obstacles: Dictionary = {}
## famille -> niveau 0 à 2
var knowledge: Dictionary = {}
## Bonus de run actifs pendant ce combat, parmi BONUSES. Vide à l'entraînement.
var bonus: Dictionary = {}
## Vagues à venir, dans l'ordre : [{family, units: [{id, kind, cell}]}]. Vide hors du Seuil.
var waves: Array[Dictionary] = []
## Nombre total de vagues, donc de sceaux du Gardien.
var waves_total: int = 0
## Identifiant de l'objectif de mission, ou -1.
var objective_id: int = -1
## Générateur réservé aux tirages futurs ; aucune règle du jalon A n'est aléatoire.
var rng_state: int = 0
## Incrémenté à chaque changement réel : une commande préparée avant est périmée.
var revision: int = 0


func clone() -> CombatState:
	var copy: CombatState = CombatState.new()
	copy.scenario = scenario
	copy.phase = phase
	copy.turn = turn
	copy.ap = ap
	copy.ap_max = ap_max
	copy.used_spells = used_spells.duplicate()
	for u: UnitState in units:
		copy.units.append(u.clone())
	copy.terrain = terrain.duplicate(true)
	copy.obstacles = obstacles.duplicate(true)
	copy.knowledge = knowledge.duplicate(true)
	copy.bonus = bonus.duplicate()
	copy.waves = waves.duplicate(true)
	copy.waves_total = waves_total
	copy.objective_id = objective_id
	copy.rng_state = rng_state
	copy.revision = revision
	return copy


func unit(id: int) -> UnitState:
	for u: UnitState in units:
		if u.id == id:
			return u
	return null


func hero() -> UnitState:
	return unit(HERO_ID)


func unit_at(cell: Vector2i) -> UnitState:
	for u: UnitState in units:
		if u.cell == cell and u.hp > 0:
			return u
	return null


func enemies() -> Array[UnitState]:
	var list: Array[UnitState] = []
	for u: UnitState in units:
		if u.team == UnitState.TEAM_ENEMY and u.hp > 0:
			list.append(u)
	list.sort_custom(func(a: UnitState, b: UnitState) -> bool: return a.id < b.id)
	return list


## Ennemis qui comptent dans une vague : tous sauf le Gardien.
func minions() -> Array[UnitState]:
	return enemies().filter(func(u: UnitState) -> bool: return u.kind != GUARDIAN)


## Sceaux intacts : un par vague pas encore vaincue.
func seals_left() -> int:
	return waves.size() + (1 if waves_total > 0 and not minions().is_empty() else 0)


func is_sealed(u: UnitState) -> bool:
	return u.kind == GUARDIAN and seals_left() > 0


## Numéro de la vague en cours, de 1 à waves_total. 0 hors du Seuil ou Gardien ouvert.
func current_wave() -> int:
	if seals_left() == 0:
		return 0
	return waves_total - seals_left() + 1


func bonus_of(key: String) -> int:
	return int(bonus.get(key, 0))


## Nom court, avec la case quand plusieurs ennemis portent le même.
func short_name(id: int) -> String:
	var named: UnitState = unit(id)
	if named == null:
		return ""
	for other: UnitState in enemies():
		if other.id != id and other.kind == named.kind:
			return "%s %s" % [named.short_name(), IsoGrid.cell_name(named.cell)]
	return named.short_name()


func is_over() -> bool:
	return phase != PLAYER


func knowledge_of(family: StringName) -> int:
	return int(knowledge.get(family, 2))


func to_dict() -> Dictionary:
	var unit_list: Array[Dictionary] = []
	for u: UnitState in units:
		unit_list.append(u.to_dict())
	var spells: Array[String] = []
	for s: StringName in used_spells:
		spells.append(String(s))
	var ground: Array[Dictionary] = []
	for cell: Vector2i in _sorted_cells(terrain):
		ground.append({"cell": [cell.x, cell.y], "kind": String(terrain[cell])})
	var blocks: Array[Dictionary] = []
	for cell: Vector2i in _sorted_cells(obstacles):
		var o: Dictionary = obstacles[cell]
		blocks.append({
			"cell": [cell.x, cell.y], "kind": String(o["kind"]),
			"blocks_move": o["blocks_move"], "blocks_sight": o["blocks_sight"],
			"destructible": o["destructible"],
		})
	var known: Dictionary = {}
	for family: StringName in knowledge:
		known[String(family)] = int(knowledge[family])
	var extra: Dictionary = {}
	for key: String in BONUSES:
		extra[key] = bonus_of(key)
	var coming: Array[Dictionary] = []
	for wave: Dictionary in waves:
		var list: Array[Dictionary] = []
		for entry: Dictionary in wave["units"]:
			var spot: Vector2i = entry["cell"]
			list.append({"id": entry["id"], "kind": String(entry["kind"]), "cell": [spot.x, spot.y]})
		coming.append({"family": String(wave["family"]), "units": list})
	return {
		"bonus": extra, "waves": coming, "waves_total": waves_total,
		"scenario": String(scenario), "phase": String(phase), "turn": turn,
		"ap": ap, "ap_max": ap_max, "used_spells": spells, "units": unit_list,
		"terrain": ground, "obstacles": blocks, "knowledge": known,
		"objective_id": objective_id, "rng_state": str(rng_state), "revision": revision,
	}


## Empreinte stable, pour comparer deux états dans les tests et à la résolution.
func fingerprint() -> String:
	return JSON.stringify(to_dict(), "", true)


static func _sorted_cells(source: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in source:
		cells.append(cell)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return IsoGrid.reading_index(a) < IsoGrid.reading_index(b))
	return cells


## Reconstruit un état, ou renvoie null si la moindre donnée est incohérente.
static func from_dict(data: Dictionary) -> CombatState:
	for key: String in ["scenario", "phase", "turn", "ap", "ap_max", "used_spells", "units",
			"terrain", "obstacles", "knowledge", "objective_id", "rng_state", "revision", "bonus", "waves", "waves_total"]:
		if not data.has(key):
			return null
	for key: String in ["turn", "ap", "ap_max", "objective_id", "revision", "waves_total"]:
		if not is_whole(data[key]):
			return null
	for key: String in ["used_spells", "units", "terrain", "obstacles", "waves"]:
		if not data[key] is Array:
			return null
	if not (data["scenario"] is String and data["phase"] is String and data["rng_state"] is String):
		return null
	if not data["knowledge"] is Dictionary or not data["bonus"] is Dictionary:
		return null
	var s: CombatState = CombatState.new()
	s.scenario = StringName(str(data["scenario"]))
	s.phase = StringName(str(data["phase"]))
	s.turn = int(data["turn"])
	s.ap = int(data["ap"])
	s.ap_max = int(data["ap_max"])
	s.objective_id = int(data["objective_id"])
	s.rng_state = str(data["rng_state"]).to_int()
	s.revision = int(data["revision"])
	if not s.phase in [PLAYER, VICTORY, DEFEAT]:
		return null
	if s.turn < 1 or s.ap_max < 1 or s.ap < 0 or s.ap > s.ap_max or s.revision < 0:
		return null
	for spell: Variant in data["used_spells"]:
		if not spell is String or not str(spell) in ["braise", "onde"]:
			return null
		s.used_spells.append(StringName(str(spell)))
	for entry: Variant in data["obstacles"]:
		var cell: Vector2i = _read_cell(entry)
		if cell == IsoGrid.INVALID or s.obstacles.has(cell):
			return null
		var o: Dictionary = entry
		for flag: String in ["blocks_move", "blocks_sight", "destructible"]:
			if not o.get(flag) is bool:
				return null
		s.obstacles[cell] = {
			"kind": StringName(str(o.get("kind", "rocher"))), "blocks_move": bool(o["blocks_move"]),
			"blocks_sight": bool(o["blocks_sight"]), "destructible": bool(o["destructible"]),
		}
	for entry: Variant in data["terrain"]:
		var cell: Vector2i = _read_cell(entry)
		if cell == IsoGrid.INVALID or s.terrain.has(cell):
			return null
		var element: StringName = StringName(str((entry as Dictionary).get("kind", "")))
		if not element in [FIRE, WATER, STEAM]:
			return null
		s.terrain[cell] = element
	for family: Variant in data["knowledge"]:
		var level: Variant = data["knowledge"][family]
		if not is_whole(level) or int(level) < 0 or int(level) > 2:
			return null
		s.knowledge[StringName(str(family))] = int(level)
	for key: Variant in data["bonus"]:
		if not key in BONUSES or not is_whole(data["bonus"][key]) or int(data["bonus"][key]) < 0:
			return null
		if int(data["bonus"][key]) > 0:
			s.bonus[key] = int(data["bonus"][key])
	s.waves_total = int(data["waves_total"])
	if not _read_units(s, data["units"]) or not _read_waves(s, data["waves"]):
		return null
	return s


static func _read_waves(s: CombatState, list: Array) -> bool:
	if s.waves_total < 0 or list.size() > s.waves_total:
		return false
	var ids: Array[int] = []
	for wave: Variant in list:
		if not wave is Dictionary or not (wave as Dictionary).get("units") is Array or (wave["units"] as Array).is_empty():
			return false
		var units_read: Array[Dictionary] = []
		for entry: Variant in wave["units"]:
			var cell: Vector2i = _read_cell(entry)
			if cell == IsoGrid.INVALID or not is_whole((entry as Dictionary).get("id")):
				return false
			var id: int = int(entry["id"])
			var kind: StringName = StringName(str(entry.get("kind", "")))
			if id in ids or s.unit(id) != null or not kind in UnitState.KINDS:
				return false
			ids.append(id)
			units_read.append({"id": id, "kind": kind, "cell": cell})
		s.waves.append({"family": StringName(str(wave.get("family", ""))), "units": units_read})
	# Un combat à sceaux contient un Gardien, vivant tant que le combat dure.
	if s.waves_total > 0 and s.phase != VICTORY:
		return s.enemies().any(func(u: UnitState) -> bool: return u.kind == GUARDIAN)
	return s.waves.is_empty()


static func _read_units(s: CombatState, list: Array) -> bool:
	for entry: Variant in list:
		var cell: Vector2i = _read_cell(entry)
		if cell == IsoGrid.INVALID:
			return false
		var d: Dictionary = entry
		for key: String in ["id", "team", "hp", "hp_max", "res_phys", "res_mag", "shield", "shield_from"]:
			if not is_whole(d.get(key)):
				return false
		var u: UnitState = UnitState.new()
		u.id = int(d["id"])
		u.kind = StringName(str(d.get("kind", "")))
		u.team = int(d["team"])
		u.family = StringName(str(d.get("family", "")))
		u.cell = cell
		u.hp = int(d["hp"])
		u.hp_max = int(d["hp_max"])
		u.res_phys = int(d["res_phys"])
		u.res_mag = int(d["res_mag"])
		u.shield = int(d["shield"])
		u.shield_from = int(d["shield_from"])
		if u.shield < 0 or (u.shield > 0) != (u.shield_from >= 0):
			return false
		if d.get("mark") != null and d["mark"] is Array and (d["mark"] as Array).size() == 2 \
				and is_whole(d["mark"][0]) and is_whole(d["mark"][1]):
			u.mark = Vector2i(int(d["mark"][0]), int(d["mark"][1]))
		else:
			return false
		if u.mark != IsoGrid.INVALID and not IsoGrid.in_grid(u.mark):
			return false
		if not u.kind in UnitState.KINDS or not u.team in [UnitState.TEAM_HERO, UnitState.TEAM_ENEMY]:
			return false
		if u.hp < 0 or u.hp > u.hp_max or s.unit(u.id) != null or s.unit_at(cell) != null:
			return false
		if s.obstacles.has(cell) and bool(s.obstacles[cell]["blocks_move"]):
			return false
		if u.hp == 0 and u.id != HERO_ID:
			return false
		s.units.append(u)
	var h: UnitState = s.hero()
	if h == null:
		return false
	var expected: StringName = PLAYER
	if h.hp == 0:
		expected = DEFEAT
	elif s.enemies().is_empty():
		expected = VICTORY
	return s.phase == expected


static func is_whole(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and floorf(value) == value)


static func _read_cell(entry: Variant) -> Vector2i:
	if not entry is Dictionary:
		return IsoGrid.INVALID
	var raw: Variant = (entry as Dictionary).get("cell")
	if not raw is Array or (raw as Array).size() != 2 or not is_whole(raw[0]) or not is_whole(raw[1]):
		return IsoGrid.INVALID
	var cell: Vector2i = Vector2i(int(raw[0]), int(raw[1]))
	return cell if IsoGrid.in_grid(cell) else IsoGrid.INVALID
