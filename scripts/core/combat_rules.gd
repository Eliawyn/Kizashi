extends RefCounted
## Règles déterministes : grille, vues, chemins, commandes du joueur, dégâts et terrain.
## Les fonctions qui modifient l'état renvoient la liste des événements à montrer.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const Regles := preload("res://data/regles.gd")
const Push := preload("res://scripts/core/push_resolver.gd")
const Targeting := preload("res://scripts/core/targeting.gd")
const Terrain := preload("res://scripts/core/terrain_rules.gd")
const Status := preload("res://scripts/core/status_rules.gd")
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
		return "un arbre" if StringName(str(s.obstacles[cell].get("kind", ""))) == &"arbre" else "un rocher"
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
	if not u.mark_cells.is_empty():
		return u.mark_cells.duplicate()
	if u.mark == IsoGrid.INVALID:
		return []
	if u.kind == CombatState.GUARDIAN:
		return ring(u.mark) if u.mark_kind == &"ring" else cross(u.mark, regles.guardian_arm)
	return [u.mark]


## Les huit voisines, diagonales comprises. Le centre reste sûr.
static func ring(center: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var cell: Vector2i = center + Vector2i(dx, dy)
			if IsoGrid.in_grid(cell):
				cells.append(cell)
	return cells


static func fan(center: Vector2i, horizontal: bool) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [center]
	var step: Vector2i = Vector2i(1, 0) if horizontal else Vector2i(0, 1)
	for side: int in [-1, 1]:
		var cell: Vector2i = center + step * side
		if IsoGrid.in_grid(cell):
			cells.append(cell)
	return cells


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
	var value: int = regles.skill_damage(skill)
	if skill == CombatCommand.STAFF:
		var focus: int = s.bonus_of("staff_focus") + s.bonus_of("staff_damage")
		if s.bonus_of("p1") > 0:
			focus = maxi(focus, 3)
		if focus > 0 and not s.staff_used:
			value += focus
	elif skill == CombatCommand.EMBER:
		value += s.bonus_of("ember_damage")
	elif skill == CombatCommand.HOOK:
		value += s.bonus_of("hook_damage")
	elif skill == CombatCommand.MENHIR:
		value += s.bonus_of("menhir_damage")
	elif skill == CombatCommand.RUBBLE:
		value += s.bonus_of("rubble_damage")
	elif skill == CombatCommand.BLAZE:
		value += s.bonus_of("blaze_damage")
	elif skill == CombatCommand.FROST:
		value += s.bonus_of("frost_damage")
	if skill in [CombatCommand.EMBER, CombatCommand.WAVE, CombatCommand.MENHIR, CombatCommand.RUBBLE,
			CombatCommand.BLAZE, CombatCommand.FROST] and s.bonus_of("p2") > 0 and s.flag("p2") == 0:
		value += 3
	return value


static func skill_range(s: CombatState, skill: StringName) -> int:
	var reach: int = regles.skill_range(skill)
	if skill == CombatCommand.WAVE:
		reach += s.bonus_of("wave_range")
	elif skill == CombatCommand.GUST:
		reach += s.bonus_of("gust_range")
	elif skill == CombatCommand.HOOK:
		reach += s.bonus_of("hook_range")
	elif skill == CombatCommand.RAIN:
		reach += s.bonus_of("rain_range")
	return reach


static func seal_reason(s: CombatState) -> String:
	var left: int = s.seals_left()
	return "Le Gardien est scellé : encore %d vague%s à vaincre." % [left, "s" if left > 1 else ""]


## Raison qui empêche d'utiliser une compétence, avant même de choisir une case.
static func skill_block_reason(s: CombatState, skill: StringName) -> String:
	if s.is_over():
		return "Le combat est terminé."
	if skill in CombatCommand.SPELLS and not skill in s.spells:
		return "%s n'est pas équipé." % CombatCommand.label(skill)
	if skill in CombatCommand.WEAPONS and skill != s.weapon and not (skill == CombatCommand.STAFF and s.weapon == &"baton"):
		return "%s n'est pas l'arme équipée." % CombatCommand.label(skill)
	if skill in s.used_spells:
		return "%s a déjà servi ce tour-ci." % CombatCommand.label(skill)
	if skill in [CombatCommand.KATANA, CombatCommand.NAGINATA, CombatCommand.MALLET] and s.staff_used:
		return "%s a déjà servi ce tour-ci." % CombatCommand.label(skill)
	var hero: UnitState = s.hero()
	if hero != null and int(hero.cooldown.get(String(skill), 0)) > 0:
		return "%s est en recharge." % CombatCommand.label(skill)
	var cost: int = skill_cost(s, skill)
	if skill == CombatCommand.MOVE and (s.flag("m3") > 0 or s.flag("m5") > 0 \
			or (s.bonus_of("m5") > 0 and s.flag("m5_used") == 0) \
			or (s.bonus_of("m1") > 0 and s.flag("m1_cells") == 1)):
		cost = 0
	if s.ap < cost:
		return "%s coûte %d PA, il en reste %d." % [CombatCommand.label(skill), cost, s.ap]
	return ""


## Coût d'un Pas de `steps` cases, en tenant compte de M1, M3 et M5.
static func move_cost(s: CombatState, steps: int) -> int:
	if steps <= 0:
		return 0
	if (s.flag("m5") > 0 or (s.bonus_of("m5") > 0 and s.flag("m5_used") == 0)) and steps <= 2:
		return 0
	var already: int = s.flag("m1_cells")
	var cost: int = 0
	for i: int in range(steps):
		if s.flag("m3") > 0 and i == 0:
			continue
		var walked: int = already + i + 1
		if s.bonus_of("m1") > 0 and walked == 2:
			continue
		cost += regles.move_cost
	if s.hero() != null and s.hero().freeze_left > 0 and cost > 0 and s.flag("gel_paid") == 0:
		cost += 1
	return cost


static func skill_cost(s: CombatState, skill: StringName, cell: Vector2i = IsoGrid.INVALID) -> int:
	var cost: int = regles.skill_cost(skill)
	if skill == CombatCommand.MOVE:
		return cost
	if s.bonus_of("s5") > 0 and s.flag("s5") == 0 and skill in [CombatCommand.EMBER, CombatCommand.WAVE] \
			and cell != IsoGrid.INVALID and s.unit_at(cell) == null:
		return 1
	return cost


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
		CombatCommand.STAFF, CombatCommand.KATANA, CombatCommand.NAGINATA, CombatCommand.MALLET:
			return _check_weapon(s, h, cmd)
		CombatCommand.EMBER, CombatCommand.WAVE, CombatCommand.GUST, CombatCommand.HOOK:
			return _check_spell(s, h, cmd)
		CombatCommand.MENHIR, CombatCommand.RUBBLE, CombatCommand.BLAZE, CombatCommand.SPORES, \
		CombatCommand.FROST, CombatCommand.RAIN:
			return _check_e_spell(s, h, cmd)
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
	var goals: Array[Vector2i] = [cell]
	var path: Array[Vector2i] = path_to(s, h.cell, goals)
	if path.is_empty():
		return _refuse("Aucun chemin jusqu'à cette case.")
	var cost: int = move_cost(s, path.size())
	if cost > s.ap:
		return _refuse("Trop loin : %d PA, il en reste %d." % [cost, s.ap])
	return _accept(cost, path)


static func _check_staff(s: CombatState, h: UnitState, cell: Vector2i) -> Dictionary:
	if IsoGrid.manhattan(h.cell, cell) != 1:
		return _refuse("Le bâton frappe une case adjacente.")
	var target: UnitState = s.unit_at(cell)
	if target == null and Terrain.tree_at(s, cell).is_empty():
		return _refuse("Aucun ennemi sur cette case.")
	if target != null and target.team != UnitState.TEAM_ENEMY:
		return _refuse("Aucun ennemi sur cette case.")
	if target != null and s.is_sealed(target):
		return _refuse(seal_reason(s))
	return _accept(regles.staff_cost, [cell])


static func _check_spell(s: CombatState, h: UnitState, cmd: CombatCommand) -> Dictionary:
	var name: String = CombatCommand.label(cmd.skill)
	if not is_cardinal(h.cell, cmd.cell):
		return _refuse("%s se lance en ligne droite." % name)
	var reach: int = skill_range(s, cmd.skill)
	var dist: int = IsoGrid.manhattan(h.cell, cmd.cell)
	if dist > reach:
		return _refuse("Hors de portée : %s va jusqu'à %d cases." % [name, reach])
	if cmd.skill == CombatCommand.HOOK and dist < regles.hook_min_range:
		return _refuse("Le Grappin commence à %d cases." % regles.hook_min_range)
	for cell: Vector2i in cells_between(h.cell, cmd.cell):
		var blocker: String = sight_blocker(s, cell)
		if blocker != "":
			return _refuse("Ligne coupée en %s par %s." % [IsoGrid.cell_name(cell), blocker])
	if s.obstacles.has(cmd.cell) and Terrain.tree_at(s, cmd.cell).is_empty():
		return _refuse("Un rocher occupe la case.")
	var target: UnitState = s.unit_at(cmd.cell)
	if target != null and target.team != UnitState.TEAM_ENEMY:
		return _refuse("Ce sort vise un ennemi ou une case libre.")
	if target != null and s.is_sealed(target):
		return _refuse(seal_reason(s))
	if cmd.skill == CombatCommand.HOOK and target == null:
		return _refuse("Le Grappin vise un ennemi.")
	if cmd.skill == CombatCommand.GUST:
		return _check_gust(s, cmd, target)
	var line: Array[Vector2i] = cells_between(h.cell, cmd.cell)
	line.append(cmd.cell)
	return _accept(skill_cost(s, cmd.skill, cmd.cell), line)


static func _gust_target_ok(s: CombatState, cell: Vector2i) -> bool:
	var probe: CombatCommand = CombatCommand.make(CombatCommand.GUST, cell, s.revision)
	var target: UnitState = s.unit_at(cell)
	if target != null:
		var dests: Array[Vector2i] = gust_destinations(s, cell, s.hero().cell)
		if dests.is_empty():
			return false
		probe.dest = dests[0]
	return check(s, probe)["ok"]


static func _check_gust(s: CombatState, cmd: CombatCommand, target: UnitState) -> Dictionary:
	if target == null:
		if s.terrain.get(cmd.cell) != CombatState.STEAM:
			return _refuse("La Rafale vise un ennemi ou une vapeur.")
		return _accept(regles.gust_cost, [cmd.cell])
	if anchored(target):
		return _refuse("Cette unité est ancrée.")
	var dests: Array[Vector2i] = gust_destinations(s, cmd.cell, s.hero().cell)
	if dests.is_empty():
		return _refuse("Aucune direction de côté.")
	if cmd.dest == IsoGrid.INVALID:
		return _refuse("Choisis la direction, à gauche ou à droite.")
	if not cmd.dest in dests:
		return _refuse("Cette case n'est pas un décalage valide.")
	return _accept(regles.gust_cost, [cmd.cell, cmd.dest])


## Directions perpendiculaires, même bloquées ou hors grille.
static func gust_destinations(s: CombatState, target: Vector2i, from: Vector2i) -> Array[Vector2i]:
	var dests: Array[Vector2i] = []
	if not is_cardinal(from, target):
		return dests
	var axis: Vector2i = (target - from).sign()
	for side: Vector2i in [Vector2i(-axis.y, axis.x), Vector2i(axis.y, -axis.x)]:
		dests.append(target + side)
	return dests


static func anchored(u: UnitState) -> bool:
	return u != null and u.kind == CombatState.GUARDIAN


static func valid_cells(s: CombatState, skill: StringName) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if skill_block_reason(s, skill) != "":
		return cells
	for i: int in range(IsoGrid.COLS * IsoGrid.ROWS):
		var cell: Vector2i = Vector2i(i % IsoGrid.COLS, i / IsoGrid.COLS)
		if skill == CombatCommand.GUST:
			if _gust_target_ok(s, cell):
				cells.append(cell)
		elif check(s, CombatCommand.make(skill, cell, s.revision))["ok"]:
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
			_after_move(s, int(verdict["cost"]), (verdict["path"] as Array).size(), events)
		CombatCommand.STAFF, CombatCommand.KATANA, CombatCommand.NAGINATA, CombatCommand.MALLET:
			_strike_weapon(s, h, cmd, events)
		CombatCommand.EMBER, CombatCommand.WAVE, CombatCommand.GUST, CombatCommand.HOOK:
			_cast(s, h, cmd, events)
		CombatCommand.MENHIR, CombatCommand.RUBBLE, CombatCommand.BLAZE, CombatCommand.SPORES, \
		CombatCommand.FROST, CombatCommand.RAIN:
			_cast_e(s, h, cmd, events)
	settle(s, events)
	return events


static func _cast(s: CombatState, h: UnitState, cmd: CombatCommand, events: Array[Dictionary]) -> void:
	s.used_spells.append(cmd.skill)
	events.append({"type": &"cast", "unit": h.id, "spell": cmd.skill, "from": h.cell, "to": cmd.cell})
	var target: UnitState = s.unit_at(cmd.cell)
	match cmd.skill:
		CombatCommand.EMBER, CombatCommand.WAVE:
			var element: StringName = CombatState.FIRE if cmd.skill == CombatCommand.EMBER else CombatState.WATER
			var created: Array = []
			var free: bool = target == null
			if target != null:
				hurt(s, target, skill_damage(s, cmd.skill), false, events, false, true)
				if s.bonus_of("p2") > 0:
					s.set_flag("p2", 1)
				if cmd.skill == CombatCommand.EMBER and s.bonus_of("s1") > 0 and target.hp > 0 \
						and target.hp < target.hp_max:
					Status.apply(s, target, Status.BURN, regles.burn_damage, regles.burn_turns, h.id, events)
				if cmd.skill == CombatCommand.WAVE and target.hp > 0:
					var push_n: int = regles.wave_push + s.bonus_of("wave_push")
					apply_forced(s, target, (cmd.cell - h.cell).sign(), push_n, regles.push_collision, events, true)
			elif not Terrain.tree_at(s, cmd.cell).is_empty():
				Terrain.hurt_tree(s, cmd.cell, skill_damage(s, cmd.skill), events)
			elif s.bonus_of("s5") > 0 and s.flag("s5") == 0:
				s.set_flag("s5", 1)
			Terrain.apply_element(s, cmd.cell, element, h.id, free, events, created)
			if s.terrain.get(cmd.cell) == CombatState.STEAM and s.bonus_of("s4") > 0 and s.flag("s4") == 0:
				set_shield(h, h.shield + 6, -2, events)
				s.set_flag("s4", 1)
		CombatCommand.HOOK:
			hurt(s, target, skill_damage(s, cmd.skill), true, events, false, true)
			if target.hp > 0:
				var dist: int = IsoGrid.manhattan(h.cell, target.cell)
				var pull: int = mini(regles.hook_pull + s.bonus_of("hook_pull"), maxi(0, dist - 1))
				var stop: Vector2i = h.cell + (target.cell - h.cell).sign()
				apply_forced(s, target, (h.cell - target.cell).sign(), pull, 0, events, true, stop)
				if s.bonus_of("m3") > 0:
					s.set_flag("m3", 1)
				if s.bonus_of("s3") > 0 and IsoGrid.manhattan(h.cell, target.cell) == 1:
					s.set_flag("s3_id", target.id)
		CombatCommand.GUST:
			if target == null:
				s.terrain.erase(cmd.cell)
				events.append({"type": &"ground", "cell": cmd.cell, "kind": &""})
			else:
				var gust_n: int = regles.gust_push + s.bonus_of("gust_push")
				apply_forced(s, target, (cmd.dest - cmd.cell).sign(), gust_n, regles.gust_collision, events, true)


static func apply_forced(s: CombatState, target: UnitState, dir: Vector2i, steps: int, coeff: int,
		events: Array[Dictionary], from_hero: bool = false, stop_at: Vector2i = IsoGrid.INVALID) -> Dictionary:
	var extra: int = s.bonus_of("impact_bonus") if from_hero else 0
	var splash: int = s.bonus_of("splash_bonus") if from_hero else 0
	var strip: int = 6 if from_hero and s.bonus_of("fracture") > 0 and s.bonus_of("fracture_used") == 0 else 0
	var plan: Dictionary = Push.preview(s, target, dir, steps, coeff, stop_at)
	if target == null or target.hp <= 0:
		return plan
	if strip > 0 and (int(plan["collision"]) > 0 or int(plan["remaining"]) > 0) and target.shield > 0:
		set_shield(target, maxi(0, target.shield - strip), target.shield_from, events)
		s.bonus["fracture_used"] = 1
	if not (plan["path"] as Array).is_empty():
		target.prev_cell = target.cell
		target.cell = plan["dest"]
		if from_hero and not target.id in s.moved_ids:
			s.moved_ids.append(target.id)
		events.append({"type": &"push", "unit": target.id, "source": CombatState.HERO_ID if from_hero else -1,
			"cell": target.cell})
	var remain: int = int(plan["remaining"])
	var impact: int = int(plan["collision"]) + extra * remain
	if impact > 0 and not anchored(target) and not s.is_sealed(target):
		hurt(s, target, impact, false, events, true)
		events.append({"type": &"impact", "unit": target.id, "amount": impact, "cell": target.cell})
	if remain > 0 and str(plan.get("blocked", "")) == "rocher":
		var block: Vector2i = target.cell + dir
		if not Terrain.tree_at(s, block).is_empty():
			Terrain.hurt_tree(s, block, remain * 3, events)
	var hit_id: int = int(plan["hit_id"])
	if hit_id >= 0:
		var other: UnitState = s.unit(hit_id)
		var collateral: int = int(plan["collateral"]) + splash
		if other != null and collateral > 0 and not s.is_sealed(other):
			hurt(s, other, collateral, false, events, true)
			events.append({"type": &"impact", "unit": other.id, "amount": collateral, "cell": other.cell})
	return plan


## Cases de portée théorique, utilisables, bloquées et trop proches.
static func range_overlay(s: CombatState, skill: StringName) -> Dictionary:
	var reach: Array[Vector2i] = range_cells(s, skill)
	var usable: Array[Vector2i] = valid_cells(s, skill)
	var blocked: Array[Vector2i] = []
	var too_close: Array[Vector2i] = []
	var h: UnitState = s.hero()
	if skill == CombatCommand.HOOK:
		for dir: Vector2i in DIRECTIONS:
			var near: Vector2i = h.cell + dir
			if IsoGrid.in_grid(near):
				too_close.append(near)
	var minimum: int = 1
	if skill == CombatCommand.MENHIR:
		minimum = regles.menhir_min_range
	elif skill == CombatCommand.RUBBLE:
		minimum = regles.rubble_min_range
	elif skill == CombatCommand.BLAZE:
		minimum = regles.blaze_min_range
	elif skill == CombatCommand.SPORES:
		minimum = regles.spores_min_range
	if minimum > 1:
		for i: int in range(IsoGrid.COLS * IsoGrid.ROWS):
			var cell: Vector2i = Vector2i(i % IsoGrid.COLS, i / IsoGrid.COLS)
			if cell != h.cell and IsoGrid.manhattan(h.cell, cell) < minimum:
				too_close.append(cell)
	var los: bool = skill in [CombatCommand.EMBER, CombatCommand.WAVE, CombatCommand.GUST,
		CombatCommand.HOOK, CombatCommand.MENHIR, CombatCommand.BLAZE, CombatCommand.FROST]
	if skill in CombatCommand.SPELLS or skill == CombatCommand.STAFF:
		for cell: Vector2i in reach:
			if cell in usable or cell in too_close:
				continue
			if los and not has_sight(s, h.cell, cell):
				blocked.append(cell)
			elif s.obstacles.has(cell) or (s.unit_at(cell) != null and skill == CombatCommand.HOOK):
				blocked.append(cell)
	return {"reach": reach, "usable": usable, "blocked": blocked, "too_close": too_close}


## Cases d'effet d'un sort ou d'une arme, centre compris.
static func effect_zone(s: CombatState, skill: StringName, cell: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if not IsoGrid.in_grid(cell):
		return cells
	match skill:
		CombatCommand.RUBBLE, CombatCommand.SPORES, CombatCommand.FROST, CombatCommand.RAIN:
			return Targeting.cross(cell)
		CombatCommand.BLAZE:
			return Targeting.square(cell)
		CombatCommand.NAGINATA:
			var h: UnitState = s.hero()
			var dir: Vector2i = (cell - h.cell).sign()
			cells.append(h.cell + dir)
			var second: Vector2i = h.cell + dir * 2
			if IsoGrid.in_grid(second):
				cells.append(second)
			return cells
		CombatCommand.MALLET:
			var h: UnitState = s.hero()
			var dir: Vector2i = (cell - h.cell).sign()
			var side: Vector2i = Vector2i(-dir.y, dir.x)
			cells.append(cell)
			if IsoGrid.in_grid(cell + side):
				cells.append(cell + side)
			if IsoGrid.in_grid(cell - side):
				cells.append(cell - side)
			return cells
		_:
			cells.append(cell)
			return cells


## Portée géométrique d'une action, même sans cible valide.
static func range_cells(s: CombatState, skill: StringName) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var h: UnitState = s.hero()
	if skill == CombatCommand.MOVE:
		for i: int in range(IsoGrid.COLS * IsoGrid.ROWS):
			var cell: Vector2i = Vector2i(i % IsoGrid.COLS, i / IsoGrid.COLS)
			if cell != h.cell and is_walkable(s, cell):
				cells.append(cell)
		return cells
	if skill in CombatCommand.WEAPONS:
		for dir: Vector2i in DIRECTIONS:
			if IsoGrid.in_grid(h.cell + dir):
				cells.append(h.cell + dir)
			if skill == CombatCommand.NAGINATA and IsoGrid.in_grid(h.cell + dir * 2):
				cells.append(h.cell + dir * 2)
		return cells
	var reach: int = skill_range(s, skill)
	if skill == CombatCommand.RAIN:
		reach += s.bonus_of("t2")
	var minimum: int = 1
	if skill == CombatCommand.HOOK:
		minimum = regles.hook_min_range
	elif skill == CombatCommand.MENHIR:
		minimum = regles.menhir_min_range
	elif skill == CombatCommand.RUBBLE:
		minimum = regles.rubble_min_range
	elif skill == CombatCommand.BLAZE:
		minimum = regles.blaze_min_range
	elif skill == CombatCommand.SPORES:
		minimum = regles.spores_min_range
	var axis_only: bool = skill in [CombatCommand.EMBER, CombatCommand.WAVE, CombatCommand.GUST,
		CombatCommand.HOOK, CombatCommand.MENHIR, CombatCommand.BLAZE]
	return Targeting.range_cells(h.cell, minimum, reach, axis_only)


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
		events: Array[Dictionary], collision: bool = false, from_hero: bool = false) -> void:
	if target == null:
		return
	var force: int = 0 if s.is_sealed(target) else (value if collision else damage_after_resistance(target, value, physical))
	if from_hero and not collision and s.bonus_of("h1") > 0 and s.flag("h1") == 0:
		force += 2
		s.set_flag("h1", 1)
	if from_hero and not collision and s.bonus_of("p3") > 0 and s.flag("p3") == 0 \
			and target.hp * 2 < target.hp_max:
		force += 3
		s.set_flag("p3", 1)
	if target.id == CombatState.HERO_ID and not collision and s.bonus_of("h2") > 0 and s.flag("h2") == 0:
		force = maxi(0, force - 2)
		s.set_flag("h2", 1)
	var before: int = target.hp
	var absorbed: int = mini(target.shield, force)
	var rest: int = force - absorbed
	var armored: int = mini(target.armor, rest)
	var amount: int = mini(target.hp, rest - armored)
	target.hp -= amount
	target.armor -= armored
	events.append({"type": &"damage", "unit": target.id, "amount": amount, "hp": target.hp,
		"absorbed": absorbed + armored})
	if absorbed > 0:
		set_shield(target, target.shield - absorbed, target.shield_from, events)
	if armored > 0:
		events.append({"type": &"armor", "unit": target.id, "value": target.armor})
	if target.id == CombatState.HERO_ID:
		_hero_survival(s, target, before, events)
	if from_hero and not collision and amount > 0 and s.bonus_of("p4") > 0 and s.bonus_of("a1") == 0 \
			and target.team == UnitState.TEAM_ENEMY:
		s.p4_remain += amount
		var heal: int = s.p4_remain / 2
		s.p4_remain = s.p4_remain % 2
		var hero: UnitState = s.hero()
		if heal > 0 and hero.hp > 0 and hero.hp < hero.hp_max:
			var gained: int = mini(heal, hero.hp_max - hero.hp)
			hero.hp += gained
			events.append({"type": &"heal", "unit": hero.id, "source": hero.id, "amount": gained, "hp": hero.hp})
	if target.hp == 0:
		events.append({"type": &"death", "unit": target.id})
		if target.id != CombatState.HERO_ID:
			s.units.erase(target)
			if s.objective_id == target.id:
				s.objective_id = -1
			for u: UnitState in s.units:
				if u.shield_from == target.id:
					set_shield(u, 0, -1, events)
			if from_hero and s.bonus_of("p5") > 0 and s.flag("p5") < 2 and s.flag("p5_turn") == 0:
				s.ap = mini(s.ap_max + 1, s.ap + 1)
				s.set_flag("p5", s.flag("p5") + 1)
				s.set_flag("p5_turn", 1)
			if s.waves_total > 0 and target.kind != CombatState.GUARDIAN and s.minions().is_empty():
				events.append({"type": &"seal", "left": s.seals_left()})


static func _hero_survival(s: CombatState, hero: UnitState, before: int, events: Array[Dictionary]) -> void:
	if hero.hp <= 0 and s.bonus_of("v5") > 0 and s.flag("v5") == 0:
		hero.hp = 1
		s.set_flag("v5", 1)
		set_shield(hero, hero.shield + 9, -2, events)
		events.append({"type": &"heal", "unit": hero.id, "source": hero.id, "amount": 1, "hp": hero.hp})
	if hero.hp > 0 and s.bonus_of("v4") > 0 and s.flag("v4") == 0 \
			and before * 10 >= hero.hp_max * 3 and hero.hp * 10 < hero.hp_max * 3:
		set_shield(hero, hero.shield + 9, -2, events)
		s.set_flag("v4", 1)


static func _check_weapon(s: CombatState, h: UnitState, cmd: CombatCommand) -> Dictionary:
	if cmd.skill == CombatCommand.NAGINATA:
		if not is_cardinal(h.cell, cmd.cell) or IsoGrid.manhattan(h.cell, cmd.cell) != 1:
			return _refuse("La Naginata vise une case adjacente.")
		return _accept(regles.naginata_cost, [cmd.cell])
	if IsoGrid.manhattan(h.cell, cmd.cell) != 1:
		if cmd.skill == CombatCommand.STAFF:
			return _refuse("Le bâton frappe une case adjacente.")
		return _refuse("L'arme frappe une case adjacente.")
	var target: UnitState = s.unit_at(cmd.cell)
	if target == null and Terrain.tree_at(s, cmd.cell).is_empty():
		return _refuse("Aucun ennemi sur cette case.")
	if target != null and s.is_sealed(target):
		return _refuse(seal_reason(s))
	return _accept(regles.skill_cost(cmd.skill), [cmd.cell])


static func _check_e_spell(s: CombatState, h: UnitState, cmd: CombatCommand) -> Dictionary:
	var axis: bool = cmd.skill in [CombatCommand.MENHIR, CombatCommand.BLAZE]
	var los: bool = cmd.skill in [CombatCommand.MENHIR, CombatCommand.BLAZE, CombatCommand.FROST]
	var minimum: int = 1
	if cmd.skill == CombatCommand.MENHIR:
		minimum = regles.menhir_min_range
	elif cmd.skill == CombatCommand.RUBBLE:
		minimum = regles.rubble_min_range
	elif cmd.skill == CombatCommand.BLAZE:
		minimum = regles.blaze_min_range
	elif cmd.skill == CombatCommand.SPORES:
		minimum = regles.spores_min_range
	var reach: int = skill_range(s, cmd.skill)
	if cmd.skill == CombatCommand.RAIN:
		reach += s.bonus_of("t2")
	if not Targeting.in_band(h.cell, cmd.cell, minimum, reach, axis):
		return _refuse("Hors de portée ou hors géométrie.")
	if los and not Targeting.has_los(s, h.cell, cmd.cell):
		return _refuse("Ligne de vue coupée.")
	if s.obstacles.has(cmd.cell) and Terrain.tree_at(s, cmd.cell).is_empty():
		return _refuse("Un rocher occupe la case.")
	if cmd.skill == CombatCommand.MENHIR:
		var target: UnitState = s.unit_at(cmd.cell)
		var tree: bool = not Terrain.tree_at(s, cmd.cell).is_empty()
		var puddle: bool = s.terrain.get(cmd.cell) == CombatState.WATER and target == null
		if target == null and not tree and not puddle:
			return _refuse("Le Menhir vise une unité, un arbre ou une flaque libre.")
		if puddle and Terrain.can_grow(s, cmd.cell, []) != "":
			return _refuse(Terrain.can_grow(s, cmd.cell, []))
	return _accept(skill_cost(s, cmd.skill, cmd.cell), [cmd.cell])


static func _strike_weapon(s: CombatState, h: UnitState, cmd: CombatCommand, events: Array[Dictionary]) -> void:
	events.append({"type": &"strike", "unit": h.id, "from": h.cell, "to": cmd.cell})
	var victim: UnitState = s.unit_at(cmd.cell)
	var dmg: int = skill_damage(s, cmd.skill)
	s.staff_used = true
	if cmd.skill == CombatCommand.NAGINATA:
		_naginata(s, h, cmd, events)
		return
	if cmd.skill == CombatCommand.MALLET:
		_mallet(s, h, cmd, events)
		return
	if cmd.skill == CombatCommand.KATANA and victim != null and victim.id in s.moved_ids:
		dmg = regles.katana_crit
	if s.bonus_of("s3") > 0 and victim != null and s.flag("s3_id") == victim.id:
		dmg += 3
		s.set_flag("s3_id", 0)
	if victim != null:
		hurt(s, victim, dmg, true, events, false, true)
	else:
		Terrain.hurt_tree(s, cmd.cell, dmg, events)
	_weapon_hooks(s, victim, events)


static func _naginata(s: CombatState, h: UnitState, cmd: CombatCommand, events: Array[Dictionary]) -> void:
	var dir: Vector2i = (cmd.cell - h.cell).sign()
	var first: Vector2i = h.cell + dir
	var second: Vector2i = h.cell + dir * 2
	var first_empty: bool = s.unit_at(first) == null and Terrain.tree_at(s, first).is_empty()
	for i: int in range(2):
		var cell: Vector2i = h.cell + dir * (i + 1)
		if not IsoGrid.in_grid(cell):
			break
		if s.obstacles.has(cell) and Terrain.tree_at(s, cell).is_empty():
			break
		var victim: UnitState = s.unit_at(cell)
		var dmg: int = regles.naginata_second if i == 1 and first_empty else regles.naginata_damage
		if victim != null:
			hurt(s, victim, dmg, true, events, false, true)
		elif not Terrain.tree_at(s, cell).is_empty():
			Terrain.hurt_tree(s, cell, dmg, events)
			break


static func _mallet(s: CombatState, h: UnitState, cmd: CombatCommand, events: Array[Dictionary]) -> void:
	var dir: Vector2i = (cmd.cell - h.cell).sign()
	var side: Vector2i = Vector2i(-dir.y, dir.x)
	var center: UnitState = s.unit_at(cmd.cell)
	if center != null:
		hurt(s, center, regles.mallet_damage, true, events, false, true)
	elif not Terrain.tree_at(s, cmd.cell).is_empty():
		Terrain.hurt_tree(s, cmd.cell, regles.mallet_damage, events)
	for cell: Vector2i in [cmd.cell + side, cmd.cell - side]:
		var other: UnitState = s.unit_at(cell)
		if other != null and other.team == UnitState.TEAM_ENEMY:
			hurt(s, other, regles.mallet_side, true, events, false, true)
		elif not Terrain.tree_at(s, cell).is_empty():
			Terrain.hurt_tree(s, cell, regles.mallet_side, events)
	if center != null and center.hp > 0:
		apply_forced(s, center, dir, 1, regles.push_collision, events, true)
	_weapon_hooks(s, center, events)


static func _weapon_hooks(s: CombatState, victim: UnitState, events: Array[Dictionary]) -> void:
	if s.bonus_of("a0") > 0 and s.flag("a0") == 0:
		set_shield(s.hero(), s.hero().shield + 2, -2, events)
		s.set_flag("a0", 1)
	if s.bonus_of("a1") > 0 and victim != null and s.flag("s3_id") == victim.id and s.flag("a1_hook") == 0:
		var cap: int = regles.armor_cap_plus if s.bonus_of("a2") > 0 else regles.armor_cap
		s.hero().armor = mini(cap, s.hero().armor + 3)
		s.set_flag("a1_hook", 1)
		events.append({"type": &"armor", "unit": s.hero().id, "value": s.hero().armor})


static func _cast_e(s: CombatState, h: UnitState, cmd: CombatCommand, events: Array[Dictionary]) -> void:
	s.used_spells.append(cmd.skill)
	events.append({"type": &"cast", "unit": h.id, "spell": cmd.skill, "from": h.cell, "to": cmd.cell})
	var created: Array = []
	match cmd.skill:
		CombatCommand.MENHIR:
			var target: UnitState = s.unit_at(cmd.cell)
			if target != null:
				hurt(s, target, skill_damage(s, cmd.skill), false, events, false, true)
			elif not Terrain.tree_at(s, cmd.cell).is_empty():
				Terrain.hurt_tree(s, cmd.cell, skill_damage(s, cmd.skill), events)
			else:
				Terrain.apply_element(s, cmd.cell, &"terre", h.id, false, events, created)
		CombatCommand.RUBBLE:
			_zone_hit(s, cmd.cell, Targeting.cross(cmd.cell), skill_damage(s, cmd.skill),
				regles.rubble_arm + s.bonus_of("rubble_damage"), false, events)
			for cell: Vector2i in Targeting.cross(cmd.cell):
				Terrain.apply_element(s, cell, &"terre", h.id, false, events, created)
		CombatCommand.BLAZE:
			var cells: Array[Vector2i] = Targeting.square(cmd.cell)
			for cell: Vector2i in cells:
				var dmg: int = skill_damage(s, cmd.skill) if cell == cmd.cell else regles.blaze_side + s.bonus_of("blaze_damage")
				var victim: UnitState = s.unit_at(cell)
				if victim != null and victim.team == UnitState.TEAM_ENEMY:
					var before: int = victim.hp
					hurt(s, victim, dmg, false, events, false, true)
					if victim.hp > 0 and victim.hp < victim.hp_max:
						Status.apply(s, victim, Status.BURN, regles.burn_damage, regles.burn_turns, h.id, events)
				elif not Terrain.tree_at(s, cell).is_empty():
					Terrain.hurt_tree(s, cell, dmg, events)
			Terrain.apply_element(s, cmd.cell, CombatState.FIRE, h.id, s.unit_at(cmd.cell) == null, events, created)
		CombatCommand.SPORES:
			for cell: Vector2i in Targeting.cross(cmd.cell):
				var victim: UnitState = s.unit_at(cell)
				if victim != null and victim.team == UnitState.TEAM_ENEMY:
					var turns: int = regles.poison_turns + (1 if s.bonus_of("t3") > 0 else 0) \
						+ s.bonus_of("spores_turns")
					Status.apply(s, victim, Status.POISON, regles.poison_damage, turns, h.id, events)
			h.cooldown["spores"] = regles.spores_cooldown + 1
		CombatCommand.FROST:
			for cell: Vector2i in Targeting.cross(cmd.cell):
				var victim: UnitState = s.unit_at(cell)
				var dmg: int = skill_damage(s, cmd.skill) + (3 if cell == cmd.cell and s.bonus_of("t4") > 0 else 0)
				if victim != null and victim.team == UnitState.TEAM_ENEMY:
					hurt(s, victim, dmg, false, events, false, true)
					if victim.hp > 0:
						Status.apply(s, victim, Status.FREEZE, regles.freeze_damage, regles.freeze_turns, h.id, events)
				elif not Terrain.tree_at(s, cell).is_empty():
					Terrain.hurt_tree(s, cell, dmg, events)
			h.cooldown["givre"] = regles.frost_cooldown + 1
		CombatCommand.RAIN:
			for cell: Vector2i in Targeting.cross(cmd.cell):
				Terrain.apply_element(s, cell, CombatState.WATER, h.id, true, events, created)
			h.cooldown["averse"] = regles.rain_cooldown + 1
	if s.bonus_of("p2") > 0 and cmd.skill in [CombatCommand.MENHIR, CombatCommand.RUBBLE, CombatCommand.BLAZE, CombatCommand.FROST]:
		s.set_flag("p2", 1)


static func _zone_hit(s: CombatState, center: Vector2i, cells: Array[Vector2i], mid: int, arm: int,
		physical: bool, events: Array[Dictionary]) -> void:
	for cell: Vector2i in cells:
		var dmg: int = mid if cell == center else arm
		var victim: UnitState = s.unit_at(cell)
		if victim != null and victim.team == UnitState.TEAM_ENEMY:
			hurt(s, victim, dmg, physical, events, false, true)
		elif not Terrain.tree_at(s, cell).is_empty():
			Terrain.hurt_tree(s, cell, dmg, events)


static func _after_move(s: CombatState, cost: int, steps: int, events: Array[Dictionary]) -> void:
	if s.hero() != null and s.hero().freeze_left > 0 and cost > 0:
		s.set_flag("gel_paid", 1)
	if s.flag("m5") > 0 or (s.bonus_of("m5") > 0 and s.flag("m5_used") == 0 and steps <= 2):
		s.set_flag("m5", 0)
		s.set_flag("m5_used", 1)
	elif s.flag("m3") > 0:
		s.set_flag("m3", 0)
		s.set_flag("m1_cells", s.flag("m1_cells") + maxi(0, steps - 1))
	else:
		s.set_flag("m1_cells", s.flag("m1_cells") + steps)
	if s.bonus_of("m4") > 0:
		s.set_flag("m4_ap", s.flag("m4_ap") + cost)
		if s.flag("m4_ap") >= 2 and s.flag("m4") == 0:
			set_shield(s.hero(), s.hero().shield + 3, -2, events)
			s.set_flag("m4", 1)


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
	elif s.enemies().is_empty() or (s.waves_total > 0 and s.unit(9) == null):
		s.phase = CombatState.VICTORY
	else:
		return false
	events.append({"type": &"end", "phase": s.phase})
	return true
