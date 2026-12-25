extends RefCounted
## Règles déterministes : grille, vues, chemins, commandes du joueur, dégâts et terrain.
## Les fonctions qui modifient l'état renvoient la liste des événements à montrer.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")

## Ordre d'égalité imposé : nord, est, sud, ouest.
const DIRECTIONS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


static func is_walkable(s: CombatState, cell: Vector2i) -> bool:
	if not IsoGrid.in_grid(cell) or s.unit_at(cell) != null:
		return false
	return not (s.obstacles.has(cell) and bool(s.obstacles[cell]["blocks_move"]))


static func blocks_passage_line(s: CombatState, cell: Vector2i) -> bool:
	return not is_walkable(s, cell)


static func blocks_sight(s: CombatState, cell: Vector2i) -> bool:
	return sight_blocker(s, cell) != ""


## Nom de ce qui coupe la vue sur une case, ou chaîne vide.
static func sight_blocker(s: CombatState, cell: Vector2i) -> String:
	if s.obstacles.has(cell) and bool(s.obstacles[cell]["blocks_sight"]):
		return "un rocher"
	if s.unit_at(cell) != null:
		return s.unit_at(cell).display_name()
	if s.terrain.get(cell) == CombatState.STEAM:
		return "la vapeur"
	return ""


static func is_cardinal(a: Vector2i, b: Vector2i) -> bool:
	return a != b and (a.x == b.x or a.y == b.y)


## Cases strictement entre a et b, sur une même ligne ou colonne.
static func cells_between(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if not is_cardinal(a, b):
		return cells
	var step: Vector2i = (b - a).sign()
	var c: Vector2i = a + step
	while c != b:
		cells.append(c)
		c += step
	return cells


## Les extrémités ne bloquent jamais : seules les cases traversées comptent.
static func has_sight(s: CombatState, a: Vector2i, b: Vector2i) -> bool:
	if not is_cardinal(a, b):
		return false
	for cell: Vector2i in cells_between(a, b):
		if blocks_sight(s, cell):
			return false
	return true


## Croix centrée sur une case, limitée à la grille. Centre d'abord.
static func cross(center: Vector2i, arm: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [center]
	for step: int in range(1, arm + 1):
		for dir: Vector2i in DIRECTIONS:
			if IsoGrid.in_grid(center + dir * step):
				cells.append(center + dir * step)
	return cells


## Cases que l'unité a déjà marquées et frappera à sa prochaine activation.
static func posed_zone(u: UnitState) -> Array[Vector2i]:
	if u.mark == IsoGrid.INVALID:
		return []
	return cross(u.mark, regles.guardian_arm if u.kind == CombatState.GUARDIAN else 0)


## La case voulue si elle est libre, sinon la plus proche, puis l'ordre de lecture.
static func free_cell_near(s: CombatState, wanted: Vector2i) -> Vector2i:
	var best: Vector2i = IsoGrid.INVALID
	for i: int in range(IsoGrid.COLS * IsoGrid.ROWS):
		var cell: Vector2i = Vector2i(i % IsoGrid.COLS, i / IsoGrid.COLS)
		if is_walkable(s, cell) and (best == IsoGrid.INVALID or IsoGrid.manhattan(cell, wanted) < IsoGrid.manhattan(best, wanted)):
			best = cell
	return best


## Distances de marche jusqu'au plus proche des buts. Les buts doivent être praticables.
static func distance_field(s: CombatState, goals: Array[Vector2i]) -> Dictionary:
	var field: Dictionary = {}
	var queue: Array[Vector2i] = []
	for goal: Vector2i in goals:
		field[goal] = 0
		queue.append(goal)
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for dir: Vector2i in DIRECTIONS:
			var next: Vector2i = cell + dir
			if not field.has(next) and is_walkable(s, next):
				field[next] = int(field[cell]) + 1
				queue.append(next)
	return field


## Plus court chemin de `from` (exclu) jusqu'à un but. Vide si aucun chemin.
static func path_to(s: CombatState, from: Vector2i, goals: Array[Vector2i]) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var field: Dictionary = distance_field(s, goals)
	var cell: Vector2i = from
	var remaining: int = -1
	while remaining != 0:
		var best: Vector2i = IsoGrid.INVALID
		var best_distance: int = -1
		for dir: Vector2i in DIRECTIONS:
			var next: Vector2i = cell + dir
			if field.has(next) and (best_distance < 0 or int(field[next]) < best_distance):
				best = next
				best_distance = int(field[next])
		if best_distance < 0:
			return []
		path.append(best)
		cell = best
		remaining = best_distance
	return path


static func damage_after_resistance(target: UnitState, value: int, physical: bool) -> int:
	return maxi(0, value - (target.res_phys if physical else target.res_mag))


# --- Commandes du joueur -------------------------------------------------------------------------

static func skill_damage(s: CombatState, skill: StringName) -> int:
	var extra: Dictionary = {CombatCommand.STAFF: "staff_damage", CombatCommand.EMBER: "ember_damage"}
	return regles.skill_damage(skill) + (s.bonus_of(extra[skill]) if extra.has(skill) else 0)


static func skill_range(s: CombatState, skill: StringName) -> int:
	return regles.skill_range(skill) + (s.bonus_of("wave_range") if skill == CombatCommand.WAVE else 0)


static func seal_reason(s: CombatState) -> String:
	var left: int = s.seals_left()
	return "Le Gardien est scellé : encore %d vague%s à vaincre." % [left, "s" if left > 1 else ""]


## Raison qui empêche d'utiliser une compétence, avant même de choisir une case.
static func skill_block_reason(s: CombatState, skill: StringName) -> String:
	if s.is_over():
		return "Le combat est terminé."
	if skill in s.used_spells:
		return "%s a déjà servi ce tour-ci." % CombatCommand.label(skill)
	var cost: int = regles.skill_cost(skill)
	if s.ap < cost:
		return "%s coûte %d PA, il en reste %d." % [CombatCommand.label(skill), cost, s.ap]
	return ""


## {ok, reason, cost, path}. Ne modifie jamais l'état.
static func check(s: CombatState, cmd: CombatCommand) -> Dictionary:
	if cmd.revision != s.revision:
		return _refuse("Cette action a déjà été résolue.")
	var blocked: String = skill_block_reason(s, cmd.skill)
	if blocked != "":
		return _refuse(blocked)
	if not IsoGrid.in_grid(cmd.cell):
		return _refuse("Hors de la grille.")
	var h: UnitState = s.hero()
	if cmd.cell == h.cell:
		return _refuse("L'héroïne ne peut pas se cibler.")
	match cmd.skill:
		CombatCommand.MOVE:
			return _check_move(s, h, cmd.cell)
		CombatCommand.STAFF:
			return _check_staff(s, h, cmd.cell)
		CombatCommand.EMBER, CombatCommand.WAVE:
			return _check_spell(s, h, cmd)
	return _refuse("Action inconnue.")


static func _refuse(reason: String) -> Dictionary:
	var none: Array[Vector2i] = []
	return {"ok": false, "reason": reason, "cost": 0, "path": none}


static func _accept(cost: int, path: Array[Vector2i]) -> Dictionary:
	return {"ok": true, "reason": "", "cost": cost, "path": path}


static func _check_move(s: CombatState, h: UnitState, cell: Vector2i) -> Dictionary:
	if s.unit_at(cell) != null:
		return _refuse("Case occupée par %s." % s.unit_at(cell).display_name())
	if not is_walkable(s, cell):
		return _refuse("Un rocher occupe la case.")
	var path: Array[Vector2i] = path_to(s, h.cell, [cell])
	if path.is_empty():
		return _refuse("Aucun chemin jusqu'à cette case.")
	var cost: int = path.size() * regles.move_cost
	if cost > s.ap:
		return _refuse("Trop loin : %d PA, il en reste %d." % [cost, s.ap])
	return _accept(cost, path)


static func _check_staff(s: CombatState, h: UnitState, cell: Vector2i) -> Dictionary:
	if IsoGrid.manhattan(h.cell, cell) != 1:
		return _refuse("Le bâton frappe une case adjacente.")
	var target: UnitState = s.unit_at(cell)
	if target == null or target.team != UnitState.TEAM_ENEMY:
		return _refuse("Aucun ennemi sur cette case.")
	if s.is_sealed(target):
		return _refuse(seal_reason(s))
	return _accept(regles.staff_cost, [cell])


static func _check_spell(s: CombatState, h: UnitState, cmd: CombatCommand) -> Dictionary:
	var name: String = CombatCommand.label(cmd.skill)
	if not is_cardinal(h.cell, cmd.cell):
		return _refuse("%s se lance en ligne droite." % name)
	var reach: int = skill_range(s, cmd.skill)
	if IsoGrid.manhattan(h.cell, cmd.cell) > reach:
		return _refuse("Hors de portée : %s va jusqu'à %d cases." % [name, reach])
	for cell: Vector2i in cells_between(h.cell, cmd.cell):
		var blocker: String = sight_blocker(s, cell)
		if blocker != "":
			return _refuse("Ligne coupée en %s par %s." % [IsoGrid.cell_name(cell), blocker])
	if s.obstacles.has(cmd.cell):
		return _refuse("Un rocher occupe la case.")
	var target: UnitState = s.unit_at(cmd.cell)
	if target != null and target.team != UnitState.TEAM_ENEMY:
		return _refuse("Ce sort vise un ennemi ou une case libre.")
	if target != null and s.is_sealed(target):
		return _refuse(seal_reason(s))
	var line: Array[Vector2i] = cells_between(h.cell, cmd.cell)
	line.append(cmd.cell)
	return _accept(regles.skill_cost(cmd.skill), line)


static func valid_cells(s: CombatState, skill: StringName) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if skill_block_reason(s, skill) != "":
		return cells
	for i: int in range(IsoGrid.COLS * IsoGrid.ROWS):
		var cell: Vector2i = Vector2i(i % IsoGrid.COLS, i / IsoGrid.COLS)
		if check(s, CombatCommand.make(skill, cell, s.revision))["ok"]:
			cells.append(cell)
	return cells


## Applique une commande valide. Une commande refusée ne change rien et renvoie une liste vide.
static func execute(s: CombatState, cmd: CombatCommand) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var verdict: Dictionary = check(s, cmd)
	if not verdict["ok"]:
		return events
	var h: UnitState = s.hero()
	s.ap -= int(verdict["cost"])
	s.revision += 1
	match cmd.skill:
		CombatCommand.MOVE:
			events.append({"type": &"move", "unit": h.id, "path": verdict["path"], "charge": false})
			h.cell = cmd.cell
		CombatCommand.STAFF:
			events.append({"type": &"strike", "unit": h.id, "from": h.cell, "to": cmd.cell})
			hurt(s, s.unit_at(cmd.cell), skill_damage(s, cmd.skill), true, events)
		CombatCommand.EMBER, CombatCommand.WAVE:
			_cast(s, h, cmd, events)
	settle(s, events)
	return events


static func _cast(s: CombatState, h: UnitState, cmd: CombatCommand, events: Array[Dictionary]) -> void:
	s.used_spells.append(cmd.skill)
	events.append({"type": &"cast", "unit": h.id, "spell": cmd.skill, "from": h.cell, "to": cmd.cell})
	var element: StringName = CombatState.FIRE if cmd.skill == CombatCommand.EMBER else CombatState.WATER
	var target: UnitState = s.unit_at(cmd.cell)
	touch_ground(s, cmd.cell, element, target == null, events)
	if target != null:
		hurt(s, target, skill_damage(s, cmd.skill), false, events)


## Feu et eau réagissent toujours ; un élément ne se pose que sur une case libre et nue.
static func touch_ground(s: CombatState, cell: Vector2i, element: StringName, is_free: bool,
		events: Array[Dictionary]) -> void:
	var present: StringName = s.terrain.get(cell, &"")
	var opposite: StringName = CombatState.WATER if element == CombatState.FIRE else CombatState.FIRE
	if present == opposite:
		s.terrain[cell] = CombatState.STEAM
	elif present == &"" and is_free:
		s.terrain[cell] = element
	else:
		return
	events.append({"type": &"ground", "cell": cell, "kind": s.terrain[cell]})


static func hurt(s: CombatState, target: UnitState, value: int, physical: bool,
		events: Array[Dictionary]) -> void:
	var force: int = 0 if s.is_sealed(target) else damage_after_resistance(target, value, physical)
	var absorbed: int = mini(target.shield, force)
	var amount: int = mini(target.hp, force - absorbed)
	target.hp -= amount
	events.append({"type": &"damage", "unit": target.id, "amount": amount, "hp": target.hp, "absorbed": absorbed})
	if absorbed > 0:
		set_shield(target, target.shield - absorbed, target.shield_from, events)
	if target.hp == 0:
		events.append({"type": &"death", "unit": target.id})
		if target.id != CombatState.HERO_ID:
			s.units.erase(target)
			if s.objective_id == target.id:
				s.objective_id = -1
			for u: UnitState in s.units:
				if u.shield_from == target.id:
					set_shield(u, 0, -1, events)
			if s.waves_total > 0 and target.kind != CombatState.GUARDIAN and s.minions().is_empty():
				events.append({"type": &"seal", "left": s.seals_left()})


static func set_shield(u: UnitState, value: int, source: int, events: Array[Dictionary]) -> void:
	u.shield = value
	u.shield_from = source if value > 0 else -1
	events.append({"type": &"shield", "unit": u.id, "value": value, "source": source})


## Constate une fin de combat. Renvoie vrai si le combat est terminé.
static func settle(s: CombatState, events: Array[Dictionary]) -> bool:
	if s.is_over():
		return true
	if s.hero().hp <= 0:
		s.phase = CombatState.DEFEAT
	elif s.enemies().is_empty():
		s.phase = CombatState.VICTORY
	else:
		return false
	events.append({"type": &"end", "phase": s.phase})
	return true
