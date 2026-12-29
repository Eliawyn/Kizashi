extends RefCounted
## Décisions ennemies et prévision. L'aperçu et la vraie fin de tour passent par play_enemy_phase.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const Rules := preload("res://scripts/core/combat_rules.gd")
const EnemyAction := preload("res://scripts/core/enemy_action.gd")
const Forecast := preload("res://scripts/core/forecast.gd")
const Scenarios := preload("res://scripts/core/scenarios.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const Push := preload("res://scripts/core/push_resolver.gd")
const Status := preload("res://scripts/core/status_rules.gd")
const Terrain := preload("res://scripts/core/terrain_rules.gd")
const Targeting := preload("res://scripts/core/targeting.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")


static func forecast(s: CombatState, spawn: bool = true) -> Forecast:
	var result: Forecast = Forecast.new()
	result.state = s.clone()
	if not s.is_over():
		play_enemy_phase(result.state, result.actions, result.events, spawn)
	return result


static func play_enemy_phase(s: CombatState, actions: Array[EnemyAction],
		events: Array[Dictionary], spawn: bool = true) -> void:
	var order: Array[int] = []
	for u: UnitState in s.enemies():
		order.append(u.id)
	s.revision += 1
	Status.pulse(s, s.hero(), events)
	if Rules.settle(s, events):
		return
	for id: int in order:
		var actor: UnitState = s.unit(id)
		if actor == null:
			continue
		_expire_shields(s, id, events)
		_begin_activation(s, actor)
		var action: EnemyAction = decide(s, actor)
		actions.append(action)
		_apply(s, actor, action, events)
		_end_activation(s, actor, events)
		if Rules.settle(s, events):
			return
	Terrain.expire_steam(s, events)
	if spawn:
		_maybe_spawn_wave(s, events)
	var hero: UnitState = s.hero()
	if s.room_shield:
		if hero != null and hero.shield_from == -2:
			Rules.set_shield(hero, 0, -1, events)
		s.room_shield = false
	s.turn += 1
	s.ap = s.ap_max
	s.used_spells.clear()
	s.staff_used = false
	_expire_m4(s, events)
	s.reset_turn_flags()
	if hero != null:
		for key: Variant in hero.cooldown.keys():
			if int(hero.cooldown[key]) > 0:
				hero.cooldown[key] = int(hero.cooldown[key]) - 1
	events.append({"type": &"turn", "turn": s.turn})


static func _begin_activation(s: CombatState, actor: UnitState) -> void:
	actor.mp = maxi(0, actor.mp_max - Status.freeze_mp(actor))
	if actor.kind == &"lotus" and s.terrain.get(actor.cell) == CombatState.WATER:
		actor.mp += 1
	for key: Variant in actor.cooldown.keys():
		if int(actor.cooldown[key]) > 0:
			actor.cooldown[key] = int(actor.cooldown[key]) - 1


static func _end_activation(s: CombatState, actor: UnitState, events: Array[Dictionary]) -> void:
	Status.pulse(s, actor, events)


static func _expire_m4(s: CombatState, events: Array[Dictionary]) -> void:
	if s.flag("m4") == 0:
		return
	var hero: UnitState = s.hero()
	if hero != null and hero.shield > 0:
		Rules.set_shield(hero, maxi(0, hero.shield - 1), hero.shield_from, events)


static func _ready(actor: UnitState, key: String) -> bool:
	return int(actor.cooldown.get(key, 0)) <= 0


static func _cool(actor: UnitState, key: String, turns: int) -> void:
	actor.cooldown[key] = turns + 1


static func _expire_shields(s: CombatState, source: int, events: Array[Dictionary]) -> void:
	for u: UnitState in s.units:
		if u.shield_from == source:
			Rules.set_shield(u, 0, source, events)


static func _maybe_spawn_wave(s: CombatState, events: Array[Dictionary]) -> void:
	if s.wave2_spawned or s.waves.is_empty():
		return
	if s.minions().is_empty() or s.turn >= 5:
		_spawn_wave(s, events)


static func _spawn_wave(s: CombatState, events: Array[Dictionary]) -> void:
	var Spawn := load("res://scripts/core/spawn_rules.gd")
	if not Spawn.place_wave(s, events):
		s.wave_waiting = true
		s.wave_waits += 1
		events.append({"type": &"wave_wait", "cells": s.pending_cells.duplicate(), "waits": s.wave_waits})
		return
	s.wave_waiting = false
	s.wave_waits = 0
	s.wave2_spawned = true


static func priority_target(s: CombatState) -> UnitState:
	var objective: UnitState = s.unit(s.objective_id)
	return objective if objective != null and objective.hp > 0 else s.hero()


static func decide(s: CombatState, actor: UnitState) -> EnemyAction:
	var target: UnitState = priority_target(s)
	if actor.kind == CombatState.GUARDIAN:
		return _decide_guardian(s, actor, target)
	if actor.mark != IsoGrid.INVALID and actor.kind == &"heron":
		return _strike_zone(s, actor, _heron_strike_type(actor), _heron_strike_damage(actor))
	if actor.charge_from != IsoGrid.INVALID and actor.kind == &"bec":
		return _resolve_heavy(s, actor, target)
	var best: EnemyAction = _base(actor, EnemyAction.WAIT)
	var best_score: int = -9999
	for dest: Vector2i in _reachable(s, actor):
		var path: Array[Vector2i] = []
		if dest != actor.cell:
			var goals: Array[Vector2i] = [dest]
			path = Rules.path_to(s, actor.cell, goals)
		if dest != actor.cell and (path.is_empty() or path.size() > actor.mp):
			continue
		var from: Vector2i = actor.cell
		actor.cell = dest
		var action: EnemyAction = _best_action(s, actor, target, path)
		actor.cell = from
		action.from = from
		var score: int = _score(s, actor, action, path.size())
		if score > best_score or (score == best_score and _better_tie(action, best)):
			best = action
			best_score = score
	return best


static func _reachable(s: CombatState, actor: UnitState) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [actor.cell]
	if actor.mp <= 0:
		return cells
	var field: Dictionary = {actor.cell: 0}
	var queue: Array[Vector2i] = [actor.cell]
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		if int(field[cell]) >= actor.mp:
			continue
		for dir: Vector2i in Rules.DIRECTIONS:
			var next: Vector2i = cell + dir
			if field.has(next) or not Rules.is_walkable(s, next):
				continue
			field[next] = int(field[cell]) + 1
			queue.append(next)
			cells.append(next)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return IsoGrid.reading_index(a) < IsoGrid.reading_index(b))
	return cells


static func _best_action(s: CombatState, actor: UnitState, target: UnitState,
		path: Array[Vector2i]) -> EnemyAction:
	match actor.kind:
		&"bec":
			return _act_bec(s, actor, target, path)
		&"cloche":
			return _act_bell(s, actor, target, path)
		&"encensoir":
			return _act_censer(s, actor, target, path)
		&"crabe":
			return _act_crab(s, actor, target, path)
		&"heron":
			return _act_heron(s, actor, target, path)
		&"lotus":
			return _act_lotus(s, actor, target, path)
	return _walk_only(actor, target, path)


static func _act_bec(s: CombatState, actor: UnitState, target: UnitState, path: Array[Vector2i]) -> EnemyAction:
	var dist: int = IsoGrid.manhattan(actor.cell, target.cell)
	if dist <= regles.beak_range and Rules.has_sight(s, actor.cell, target.cell):
		if _ready(actor, "heavy") and path.is_empty() and dist >= 4 and dist <= 5:
			var aim: EnemyAction = _towards(actor, target, EnemyAction.MARK)
			aim.amount = 1
			aim.delayed = true
			aim.line = Rules.cells_between(actor.cell, target.cell)
			aim.line.append(target.cell)
			aim.aimed = aim.line.duplicate()
			aim.path = path
			aim.to = actor.cell
			return aim
		var shot: EnemyAction = _attack(actor, target, EnemyAction.SHOT, regles.beak_damage)
		shot.path = path
		shot.to = actor.cell
		return shot
	var spark: EnemyAction = _bec_spark(s, actor, target, path)
	if spark != null:
		return spark
	return _walk_only(actor, target, path)


static func _bec_spark(s: CombatState, actor: UnitState, target: UnitState, path: Array[Vector2i]) -> EnemyAction:
	var dist: int = IsoGrid.manhattan(actor.cell, target.cell)
	if dist < regles.beak_spark_min or dist > regles.beak_spark_max:
		return null
	var spark: EnemyAction = _attack(actor, target, EnemyAction.SPARK, regles.beak_spark_damage)
	spark.path = path
	spark.to = actor.cell
	spark.amount = Rules.damage_after_resistance(target, regles.beak_spark_damage, false)
	return spark


static func _act_bell(s: CombatState, actor: UnitState, target: UnitState, path: Array[Vector2i]) -> EnemyAction:
	if IsoGrid.manhattan(actor.cell, target.cell) == 1:
		var strike: EnemyAction = _attack(actor, target, EnemyAction.STRIKE, regles.bell_damage)
		strike.path = path
		strike.to = actor.cell
		return strike
	if _ready(actor, "charge") and path.size() <= regles.bell_charge_walk and _can_charge(s, actor, target):
		var charge: EnemyAction = _attack(actor, target, EnemyAction.CHARGE, regles.bell_damage)
		charge.to = target.cell - (target.cell - actor.cell).sign()
		charge.path = path
		return charge
	var tree_cell: Vector2i = _blocking_tree(s, actor, target)
	if tree_cell != IsoGrid.INVALID:
		var smash: EnemyAction = _base(actor, EnemyAction.SMASH)
		smash.target_cell = tree_cell
		smash.amount = regles.bell_tree_damage
		smash.path = path
		smash.to = actor.cell
		smash.line = [tree_cell]
		return smash
	return _walk_only(actor, target, path)


static func _blocking_tree(s: CombatState, actor: UnitState, target: UnitState) -> Vector2i:
	if not Rules.is_cardinal(actor.cell, target.cell):
		return IsoGrid.INVALID
	var dist: int = IsoGrid.manhattan(actor.cell, target.cell)
	if dist < 2 or dist > regles.bell_range:
		return IsoGrid.INVALID
	for cell: Vector2i in Rules.cells_between(actor.cell, target.cell):
		if not Terrain.tree_at(s, cell).is_empty():
			return cell
		if Rules.blocks_passage_line(s, cell):
			return IsoGrid.INVALID
	return IsoGrid.INVALID


static func _act_censer(s: CombatState, actor: UnitState, target: UnitState, path: Array[Vector2i]) -> EnemyAction:
	var ally: UnitState = _ally_to_heal(s, actor)
	if ally != null:
		var heal: EnemyAction = _towards(actor, ally, EnemyAction.HEAL)
		heal.amount = mini(regles.censer_heal, ally.hp_max - ally.hp)
		heal.path = path
		heal.to = actor.cell
		return heal
	if IsoGrid.manhattan(actor.cell, target.cell) == 1:
		var strike: EnemyAction = _attack(actor, target, EnemyAction.STRIKE, regles.censer_damage)
		strike.path = path
		strike.to = actor.cell
		return strike
	if _ready(actor, "incense") and IsoGrid.manhattan(actor.cell, target.cell) <= regles.censer_incense_range \
			and Rules.has_sight(s, actor.cell, target.cell):
		var bolt: EnemyAction = _attack(actor, target, EnemyAction.INCENSE, regles.censer_incense_damage)
		bolt.path = path
		bolt.to = actor.cell
		return bolt
	var spores: EnemyAction = _censer_spores(s, actor, target, path)
	if spores != null:
		return spores
	return _walk_only(actor, target, path)


static func _censer_spores(s: CombatState, actor: UnitState, target: UnitState, path: Array[Vector2i]) -> EnemyAction:
	var dist: int = IsoGrid.manhattan(actor.cell, target.cell)
	if dist < 2 or dist > 4 or not Targeting.has_los(s, actor.cell, target.cell):
		return null
	if target.poison_left >= 2:
		return null
	var spores: EnemyAction = _towards(actor, target, EnemyAction.SPORES)
	spores.amount = 2
	spores.path = path
	spores.to = actor.cell
	return spores


static func _act_crab(s: CombatState, actor: UnitState, target: UnitState, path: Array[Vector2i]) -> EnemyAction:
	if IsoGrid.manhattan(actor.cell, target.cell) == 1:
		var heavy: bool = _ready(actor, "heavy")
		var push: EnemyAction = _attack(actor, target, EnemyAction.PUSH, regles.crab_damage)
		push.amount = regles.crab_damage
		push.path = path
		push.to = actor.cell
		push.push_to = target.cell + (target.cell - actor.cell).sign() * (regles.crab_heavy_push if heavy else regles.crab_push)
		if heavy:
			push.delayed = true
		return push
	var earth: EnemyAction = _crab_earth(s, actor, path)
	if earth != null:
		return earth
	return _walk_only(actor, target, path)


static func _crab_earth(s: CombatState, actor: UnitState, path: Array[Vector2i]) -> EnemyAction:
	if not _ready(actor, "earth"):
		return null
	for i: int in range(IsoGrid.COLS * IsoGrid.ROWS):
		var cell: Vector2i = Vector2i(i % IsoGrid.COLS, i / IsoGrid.COLS)
		var dist: int = IsoGrid.manhattan(actor.cell, cell)
		if dist < 1 or dist > 3:
			continue
		if s.terrain.get(cell) != CombatState.WATER or s.unit_at(cell) != null:
			continue
		if dist > 1 and not Targeting.has_los(s, actor.cell, cell):
			continue
		if Terrain.can_grow(s, cell, []) != "":
			continue
		var earth: EnemyAction = _base(actor, EnemyAction.EARTH)
		earth.target_cell = cell
		earth.path = path
		earth.to = actor.cell
		earth.line = [cell]
		earth.delayed = true
		return earth
	return null


static func _act_heron(s: CombatState, actor: UnitState, target: UnitState, path: Array[Vector2i]) -> EnemyAction:
	if IsoGrid.manhattan(actor.cell, target.cell) <= regles.heron_range:
		var kind: int = _heron_pattern(s, target.cell, actor)
		var cells: Array[Vector2i] = [target.cell]
		if kind == 1:
			cells = Rules.fan(target.cell, _fan_horizontal(s, target.cell))
		elif kind == 2:
			cells = Rules.cross(target.cell, 1)
		var aim: EnemyAction = _aim(actor, target, cells)
		aim.path = path
		aim.to = actor.cell
		aim.amount = kind
		return aim
	return _walk_only(actor, target, path)


static func _act_lotus(s: CombatState, actor: UnitState, target: UnitState, path: Array[Vector2i]) -> EnemyAction:
	var friend: UnitState = _ally_to_shield(s, actor)
	if friend != null:
		var cover: EnemyAction = _towards(actor, friend, EnemyAction.SHIELD)
		var strong: bool = _ready(actor, "strong")
		cover.amount = regles.lotus_strong_shield if strong else regles.lotus_shield
		cover.path = path
		cover.to = actor.cell
		if strong:
			cover.delayed = true
		return cover
	if IsoGrid.manhattan(actor.cell, target.cell) <= regles.lotus_range \
			and Rules.has_sight(s, actor.cell, target.cell):
		var bolt: EnemyAction = _attack(actor, target, EnemyAction.INCENSE, regles.lotus_damage)
		bolt.path = path
		bolt.to = actor.cell
		return bolt
	var jet: EnemyAction = _lotus_jet(s, actor, target, path)
	if jet != null:
		return jet
	return _walk_only(actor, target, path)


static func _lotus_jet(s: CombatState, actor: UnitState, target: UnitState, path: Array[Vector2i]) -> EnemyAction:
	var dist: int = IsoGrid.manhattan(actor.cell, target.cell)
	if dist >= 1 and dist <= 3 and Targeting.has_los(s, actor.cell, target.cell):
		var jet: EnemyAction = _attack(actor, target, EnemyAction.JET, regles.lotus_damage)
		jet.path = path
		jet.to = actor.cell
		jet.amount = Rules.damage_after_resistance(target, regles.lotus_damage, false)
		return jet
	for ally: UnitState in s.enemies():
		if ally.burn_left <= 0:
			continue
		var ad: int = IsoGrid.manhattan(actor.cell, ally.cell)
		if ad >= 1 and ad <= 4:
			var water: EnemyAction = _towards(actor, ally, EnemyAction.JET)
			water.amount = 0
			water.path = path
			water.to = actor.cell
			return water
	return null


static func _decide_guardian(s: CombatState, actor: UnitState, target: UnitState) -> EnemyAction:
	if s.is_sealed(actor):
		return _decide_sealed(s, actor, target)
	if actor.mark != IsoGrid.INVALID and s.flag("g_sealed_mark") > 0:
		var kind: StringName = actor.mark_kind
		var strike: StringName = EnemyAction.FISSURE if kind == &"fissure" else EnemyAction.CROSS
		var hit: EnemyAction = _strike_zone(s, actor, strike, regles.guardian_sealed_damage)
		hit.line = Rules.posed_zone(actor)
		return hit
	if actor.mark == IsoGrid.INVALID:
		return _guardian_aim(s, actor, target)
	var kind: StringName = actor.mark_kind
	var value: int = regles.guardian_damage
	var strike: StringName = EnemyAction.CROSS
	if kind == &"ring":
		value = regles.guardian_ring_damage
		strike = EnemyAction.RING
	elif kind == &"fissure":
		value = regles.guardian_fissure_damage
		strike = EnemyAction.FISSURE
	var hit: EnemyAction = _strike_zone(s, actor, strike, value)
	var next: EnemyAction = _guardian_aim(s, actor, target)
	hit.aimed = next.aimed
	hit.push_to = next.target_cell
	hit.line = Rules.posed_zone(actor)
	return hit


static func _decide_sealed(s: CombatState, actor: UnitState, target: UnitState) -> EnemyAction:
	if actor.mark != IsoGrid.INVALID:
		var kind: StringName = actor.mark_kind
		var strike: StringName = EnemyAction.FISSURE if kind == &"fissure" else EnemyAction.CROSS
		var hit: EnemyAction = _strike_zone(s, actor, strike, regles.guardian_sealed_damage)
		hit.line = Rules.posed_zone(actor)
		return hit
	if s.turn % 2 == 0:
		return _base(actor, EnemyAction.SEALED)
	var cells: Array[Vector2i] = Rules.cross(target.cell, regles.guardian_arm)
	var mode: int = actor.pattern % 2
	if mode == 1:
		cells = _fissure(target.cell, target.cell.x == actor.cell.x)
	if not _has_exit(s, target.cell, cells, 2):
		cells = _fissure(target.cell, target.cell.x != actor.cell.x)
		mode = 1
	if not _has_exit(s, target.cell, cells, 2):
		return _base(actor, EnemyAction.SEALED)
	var aim: EnemyAction = _aim(actor, target, cells)
	aim.amount = mode
	aim.delayed = true
	return aim


static func _guardian_aim(s: CombatState, actor: UnitState, target: UnitState) -> EnemyAction:
	var mode: int = actor.pattern % 3
	var cells: Array[Vector2i] = Rules.cross(target.cell, regles.guardian_arm)
	if mode == 1:
		cells = Rules.ring(target.cell)
	elif mode == 2:
		cells = _fissure(target.cell, target.cell.x == actor.cell.x)
	if mode == 0 and not _has_exit(s, target.cell, cells, 2):
		cells = Rules.ring(target.cell)
		mode = 1
	var aim: EnemyAction = _aim(actor, target, cells)
	aim.amount = mode
	if actor.hp <= regles.guardian_phase_hp:
		aim.line = _secondary(s, target.cell, cells)
		var zone: Array[Vector2i] = cells.duplicate()
		for extra: Vector2i in aim.line:
			if not extra in zone:
				zone.append(extra)
		if not aim.line.is_empty() and not _has_exit(s, target.cell, zone, 3):
			aim.line = []
	return aim


static func _fissure(center: Vector2i, column: bool) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if column:
		for y: int in range(IsoGrid.ROWS):
			cells.append(Vector2i(center.x, y))
	else:
		for x: int in range(IsoGrid.COLS):
			cells.append(Vector2i(x, center.y))
	return cells


static func _secondary(s: CombatState, hero: Vector2i, primary: Array[Vector2i]) -> Array[Vector2i]:
	for dir: Vector2i in Rules.DIRECTIONS:
		var cell: Vector2i = hero + dir
		if IsoGrid.in_grid(cell) and not cell in primary and Rules.is_walkable(s, cell):
			return [cell]
	return []


static func _resolve_heavy(s: CombatState, actor: UnitState, target: UnitState) -> EnemyAction:
	var shot: EnemyAction = _base(actor, EnemyAction.HEAVY)
	shot.target_id = target.id
	shot.target_name = target.display_name()
	shot.target_cell = target.cell
	shot.line = []
	if actor.cell != actor.charge_from:
		return shot
	var dir: Vector2i = (target.cell - actor.cell).sign() if Rules.is_cardinal(actor.cell, target.cell) \
		else Vector2i.ZERO
	if dir == Vector2i.ZERO:
		return shot
	var cell: Vector2i = actor.cell + dir
	while IsoGrid.in_grid(cell):
		shot.line.append(cell)
		if not Rules.has_sight(s, actor.cell, cell) and cell != actor.cell:
			break
		if s.unit_at(cell) != null or (s.obstacles.has(cell) and bool(s.obstacles[cell]["blocks_sight"])):
			break
		cell += dir
	if target.cell in shot.line:
		shot.amount = Rules.damage_after_resistance(target, regles.beak_heavy_damage, true)
	return shot


static func _score(s: CombatState, actor: UnitState, action: EnemyAction, walked: int) -> int:
	var score: int = 0
	match action.type:
		EnemyAction.SHOT, EnemyAction.STRIKE, EnemyAction.CHARGE, EnemyAction.PUSH, \
		EnemyAction.INCENSE, EnemyAction.HEAVY, EnemyAction.SPARK, EnemyAction.JET, \
		EnemyAction.SPORES, EnemyAction.SMASH:
			score += 40 + action.amount * 8
		EnemyAction.EARTH:
			score += 34
		EnemyAction.HEAL, EnemyAction.SHIELD:
			score += 36 + action.amount * 6
		EnemyAction.MARK:
			score += (40 + regles.beak_heavy_damage * 8) if actor.kind == &"bec" else 30
		EnemyAction.STEP:
			score += 8
		_:
			score += 0
	if actor.kind == &"bec":
		var dist: int = IsoGrid.manhattan(action.to, priority_target(s).cell)
		if dist >= 3 and dist <= 5:
			score += 6
		if dist <= 1:
			score -= 8
	if actor.kind == &"lotus" and s.terrain.get(action.to) == CombatState.WATER:
		score += 4
	if action.to == actor.prev_cell:
		score -= 3
	score -= walked
	return score


static func _better_tie(a: EnemyAction, b: EnemyAction) -> bool:
	if a.path.size() != b.path.size():
		return a.path.size() < b.path.size()
	if a.to != b.to:
		return a.to.x < b.to.x or (a.to.x == b.to.x and a.to.y < b.to.y)
	return String(a.type) < String(b.type)


static func _walk_only(actor: UnitState, target: UnitState, path: Array[Vector2i]) -> EnemyAction:
	if path.is_empty():
		var wait: EnemyAction = _base(actor, EnemyAction.WAIT)
		wait.target_id = target.id
		wait.target_cell = target.cell
		return wait
	var step: EnemyAction = _step_to(actor, target, path[path.size() - 1])
	step.path = path
	return step


static func _heron_pattern(s: CombatState, center: Vector2i, actor: UnitState) -> int:
	var exits: int = 0
	for dir: Vector2i in Rules.DIRECTIONS:
		if Rules.is_walkable(s, center + dir):
			exits += 1
	if exits <= 2 and _ready(actor, "cross"):
		return 2
	if exits <= 3:
		return 1
	var kind: int = actor.pattern % 3
	if kind == 2 and not _ready(actor, "cross"):
		return 0
	return kind


static func _threatened(s: CombatState, ally: UnitState) -> bool:
	if ally.hp < ally.hp_max:
		return true
	var hero: UnitState = s.hero()
	return hero != null and IsoGrid.manhattan(ally.cell, hero.cell) <= 3


static func _fan_horizontal(s: CombatState, center: Vector2i) -> bool:
	var horizontal: int = 0
	var vertical: int = 0
	for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0)]:
		if Rules.is_walkable(s, center + dir):
			horizontal += 1
	for dir: Vector2i in [Vector2i(0, 1), Vector2i(0, -1)]:
		if Rules.is_walkable(s, center + dir):
			vertical += 1
	return horizontal >= vertical


static func _has_exit(s: CombatState, start: Vector2i, zone: Array[Vector2i], steps: int) -> bool:
	var seen: Dictionary = {start: 0}
	var queue: Array[Vector2i] = [start]
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		if int(seen[cell]) >= steps:
			continue
		for dir: Vector2i in Rules.DIRECTIONS:
			var next: Vector2i = cell + dir
			if seen.has(next) or not Rules.is_walkable(s, next):
				continue
			seen[next] = int(seen[cell]) + 1
			if not next in zone:
				return true
			queue.append(next)
	return false


static func _step_to(actor: UnitState, target: UnitState, cell: Vector2i) -> EnemyAction:
	var action: EnemyAction = _base(actor, EnemyAction.STEP)
	action.to = cell
	action.path = [cell]
	action.target_id = target.id
	action.target_name = target.display_name()
	action.target_cell = target.cell
	return action


static func _can_charge(s: CombatState, actor: UnitState, target: UnitState) -> bool:
	if not Rules.is_cardinal(actor.cell, target.cell):
		return false
	var dist: int = IsoGrid.manhattan(actor.cell, target.cell)
	if dist < 2 or dist > regles.bell_range:
		return false
	for cell: Vector2i in Rules.cells_between(actor.cell, target.cell):
		if Rules.blocks_passage_line(s, cell):
			return false
	return true


static func _ally_to_heal(s: CombatState, actor: UnitState) -> UnitState:
	var best: UnitState = null
	for ally: UnitState in s.enemies():
		if ally.id == actor.id or ally.hp >= ally.hp_max:
			continue
		if IsoGrid.manhattan(actor.cell, ally.cell) > regles.censer_range:
			continue
		if not Rules.has_sight(s, actor.cell, ally.cell):
			continue
		if best == null or ally.hp_max - ally.hp > best.hp_max - best.hp:
			best = ally
	return best


static func _chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


static func _ally_to_shield(s: CombatState, actor: UnitState) -> UnitState:
	var best: UnitState = null
	for ally: UnitState in s.enemies():
		if ally.id != actor.id and _chebyshev(actor.cell, ally.cell) <= regles.lotus_range \
				and _threatened(s, ally) and (best == null or ally.hp < best.hp):
			best = ally
	return best


static func _aim(actor: UnitState, target: UnitState, cells: Array[Vector2i]) -> EnemyAction:
	var action: EnemyAction = _base(actor, EnemyAction.MARK)
	action.target_id = target.id
	action.target_name = target.display_name()
	action.target_cell = target.cell
	action.aimed = cells
	return action


static func _heron_strike_type(actor: UnitState) -> StringName:
	if actor.mark_kind == &"fan":
		return EnemyAction.FAN
	if actor.mark_kind == &"cross":
		return EnemyAction.CROSS
	return EnemyAction.SLAM


static func _heron_strike_damage(actor: UnitState) -> int:
	if actor.mark_kind == &"slam" or actor.mark_kind == &"":
		return regles.heron_damage
	return regles.heron_fan_damage if actor.mark_kind == &"fan" else regles.heron_cross_damage


static func _strike_zone(s: CombatState, actor: UnitState, type: StringName, value: int) -> EnemyAction:
	var action: EnemyAction = _base(actor, type)
	action.target_cell = actor.mark
	action.line = Rules.posed_zone(actor)
	for cell: Vector2i in actor.extra_cells:
		if not cell in action.line:
			action.line.append(cell)
	var hero: UnitState = s.hero()
	if hero.cell in action.line:
		action.target_id = hero.id
		action.target_name = hero.display_name()
		action.amount = Rules.damage_after_resistance(hero, value, true)
	return action


static func _hit_zone(s: CombatState, action: EnemyAction, value: int, events: Array[Dictionary]) -> void:
	events.append({"type": &"zone", "unit": action.unit_id, "cells": action.line})
	var actor: UnitState = s.unit(action.unit_id)
	for u: UnitState in s.units.duplicate():
		if u.team != UnitState.TEAM_HERO or u.hp <= 0 or not u.cell in action.line:
			continue
		var dealt: int = value
		if actor != null and u.cell in actor.extra_cells and not u.cell in Rules.posed_zone(actor):
			dealt = mini(dealt, regles.guardian_secondary_damage)
		elif actor != null and u.cell in actor.extra_cells:
			dealt = maxi(value, regles.guardian_secondary_damage)
		Rules.hurt(s, u, dealt, true, events)


static func _base(actor: UnitState, type: StringName) -> EnemyAction:
	var action: EnemyAction = EnemyAction.new()
	action.unit_id = actor.id
	action.family = actor.family
	action.type = type
	action.from = actor.cell
	action.to = actor.cell
	return action


static func _towards(actor: UnitState, target: UnitState, type: StringName) -> EnemyAction:
	var action: EnemyAction = _base(actor, type)
	action.target_id = target.id
	action.target_name = target.display_name()
	action.target_cell = target.cell
	action.line = Rules.cells_between(actor.cell, target.cell)
	action.line.append(target.cell)
	return action


static func _attack(actor: UnitState, target: UnitState, type: StringName, value: int) -> EnemyAction:
	var action: EnemyAction = _towards(actor, target, type)
	action.amount = Rules.damage_after_resistance(target, value,
		not type in [EnemyAction.INCENSE, EnemyAction.SPARK, EnemyAction.JET, EnemyAction.SPORES])
	return action


static func _apply(s: CombatState, actor: UnitState, action: EnemyAction,
		events: Array[Dictionary]) -> void:
	if not action.path.is_empty() and action.type != EnemyAction.CHARGE:
		_move_actor(actor, action, events)
	match action.type:
		EnemyAction.STEP:
			pass
		EnemyAction.SHOT:
			events.append({"type": &"shot", "unit": actor.id, "from": actor.cell, "to": action.target_cell})
			_hit(s, action, regles.beak_damage, events)
		EnemyAction.HEAVY:
			events.append({"type": &"shot", "unit": actor.id, "from": actor.cell, "to": action.target_cell})
			if action.amount > 0:
				_hit(s, action, regles.beak_heavy_damage, events)
			actor.charge_from = IsoGrid.INVALID
			_cool(actor, "heavy", regles.beak_heavy_cooldown)
		EnemyAction.CHARGE:
			if not action.path.is_empty():
				_move_actor(actor, action, events)
			if action.to != actor.cell:
				var run: Array[Vector2i] = Rules.cells_between(actor.cell, action.target_cell)
				events.append({"type": &"move", "unit": actor.id, "path": run, "charge": true})
				actor.cell = action.to
			events.append({"type": &"strike", "unit": actor.id, "from": actor.cell, "to": action.target_cell})
			_hit(s, action, regles.bell_damage, events)
			var pushed: UnitState = s.unit(action.target_id)
			if pushed != null and pushed.hp > 0:
				Rules.apply_forced(s, pushed, (pushed.cell - actor.cell).sign(), 1, regles.push_collision, events)
			_cool(actor, "charge", regles.bell_charge_cooldown)
		EnemyAction.STRIKE:
			events.append({"type": &"strike", "unit": actor.id, "from": actor.cell, "to": action.target_cell})
			var melee: int = regles.bell_damage if actor.kind == &"cloche" else (
				regles.lotus_damage if actor.kind == &"lotus" else regles.censer_damage)
			_hit(s, action, melee, events)
		EnemyAction.INCENSE:
			events.append({"type": &"shot", "unit": actor.id, "from": actor.cell, "to": action.target_cell})
			Rules.hurt(s, s.unit(action.target_id),
				regles.lotus_damage if actor.kind == &"lotus" else regles.censer_incense_damage, false, events)
			if actor.kind == &"encensoir":
				_cool(actor, "incense", regles.censer_incense_cooldown)
		EnemyAction.HEAL:
			var ally: UnitState = s.unit(action.target_id)
			if ally != null:
				ally.hp = mini(ally.hp_max, ally.hp + action.amount)
				events.append({"type": &"heal", "unit": ally.id, "source": actor.id,
					"amount": action.amount, "hp": ally.hp})
		EnemyAction.PUSH:
			events.append({"type": &"strike", "unit": actor.id, "from": actor.cell, "to": action.target_cell})
			_hit(s, action, regles.crab_damage, events)
			var victim: UnitState = s.unit(action.target_id)
			if victim != null and victim.hp > 0:
				var steps: int = regles.crab_heavy_push if action.delayed else regles.crab_push
				Rules.apply_forced(s, victim, (victim.cell - actor.cell).sign(), steps, regles.push_collision, events)
			if action.delayed:
				_cool(actor, "heavy", regles.crab_heavy_cooldown)
		EnemyAction.MARK:
			if actor.kind == &"bec":
				actor.charge_from = actor.cell
				events.append({"type": &"mark", "unit": actor.id, "cells": action.line})
			else:
				_pose(actor, action, events)
				actor.pattern += 1
				if actor.kind == CombatState.GUARDIAN and s.is_sealed(actor):
					s.set_flag("g_sealed_mark", 1)
				if actor.kind == &"heron" and action.amount == 2:
					_cool(actor, "cross", regles.heron_cross_cooldown)
				if actor.kind == &"heron":
					var marked: UnitState = s.unit(action.target_id)
					if marked != null and marked.hp > 0:
						Rules.hurt(s, marked, regles.heron_splash, false, events)
						var created: Array = []
						Terrain.apply_element(s, marked.cell, CombatState.WATER, actor.id, false, events, created)
		EnemyAction.SLAM, EnemyAction.FAN, EnemyAction.CROSS, EnemyAction.RING, EnemyAction.FISSURE:
			_clear_mark(actor)
			var zone_damage: int = regles.heron_damage
			if action.type == EnemyAction.FAN:
				zone_damage = regles.heron_fan_damage
			elif action.type == EnemyAction.CROSS and actor.kind == &"heron":
				zone_damage = regles.heron_cross_damage
			elif action.type == EnemyAction.CROSS:
				zone_damage = regles.guardian_sealed_damage if s.flag("g_sealed_mark") > 0 \
					or s.is_sealed(actor) else regles.guardian_damage
			elif action.type == EnemyAction.RING:
				zone_damage = regles.guardian_ring_damage
			elif action.type == EnemyAction.FISSURE:
				zone_damage = regles.guardian_sealed_damage if s.flag("g_sealed_mark") > 0 \
					or s.is_sealed(actor) else regles.guardian_fissure_damage
			_hit_zone(s, action, zone_damage, events)
			s.set_flag("g_sealed_mark", 0)
			if actor.kind == CombatState.GUARDIAN and s.hero().hp > 0 and not s.is_sealed(actor):
				_pose(actor, action, events)
				actor.pattern += 1
			elif actor.kind == CombatState.GUARDIAN:
				actor.pattern += 1
		EnemyAction.SHIELD:
			Rules.set_shield(s.unit(action.target_id), action.amount, actor.id, events)
			actor.pattern += 1
			if action.delayed:
				_cool(actor, "strong", regles.lotus_strong_cooldown)
		EnemyAction.SPARK:
			events.append({"type": &"shot", "unit": actor.id, "from": actor.cell, "to": action.target_cell})
			Rules.hurt(s, s.unit(action.target_id), regles.beak_spark_damage, false, events)
			var spark_created: Array = []
			Terrain.apply_element(s, action.target_cell, CombatState.FIRE, actor.id, false, events, spark_created)
		EnemyAction.SPORES:
			var poisoned: UnitState = s.unit(action.target_id)
			if poisoned != null:
				Status.apply(s, poisoned, Status.POISON, 2, 2, actor.id, events)
		EnemyAction.JET:
			events.append({"type": &"shot", "unit": actor.id, "from": actor.cell, "to": action.target_cell})
			if action.amount > 0:
				Rules.hurt(s, s.unit(action.target_id), regles.lotus_damage, false, events)
			var jet_created: Array = []
			Terrain.apply_element(s, action.target_cell, CombatState.WATER, actor.id, true, events, jet_created)
		EnemyAction.EARTH:
			var earth_created: Array = []
			Terrain.apply_element(s, action.target_cell, &"terre", actor.id, false, events, earth_created)
			_cool(actor, "earth", 2)
		EnemyAction.SMASH:
			Terrain.hurt_tree(s, action.target_cell, regles.bell_tree_damage, events)
		EnemyAction.WAIT, EnemyAction.SEALED:
			events.append({"type": &"wait", "unit": actor.id})
	if actor.kind == &"bec" and actor.charge_from != IsoGrid.INVALID and actor.cell != actor.charge_from:
		actor.charge_from = IsoGrid.INVALID
		_cool(actor, "heavy", regles.beak_heavy_cooldown)


static func _pose(actor: UnitState, action: EnemyAction, events: Array[Dictionary]) -> void:
	actor.mark = action.push_to if actor.kind == CombatState.GUARDIAN and action.push_to != IsoGrid.INVALID \
		else (action.target_cell if actor.kind == CombatState.GUARDIAN else action.aimed[0])
	if actor.kind == CombatState.GUARDIAN:
		if action.delayed:
			actor.mark_kind = &"fissure" if action.amount == 1 else &"cross"
		else:
			actor.mark_kind = &"ring" if action.amount == 1 else (&"fissure" if action.amount == 2 else &"cross")
		actor.extra_cells = action.line.duplicate()
	elif actor.kind == &"heron":
		actor.mark_kind = &"cross" if action.aimed.size() >= 5 else (&"fan" if action.aimed.size() > 1 else &"slam")
	actor.mark_cells = action.aimed.duplicate()
	events.append({"type": &"mark", "unit": actor.id, "cells": action.aimed})


static func _clear_mark(actor: UnitState) -> void:
	actor.mark = IsoGrid.INVALID
	actor.mark_kind = &""
	actor.mark_cells.clear()
	actor.extra_cells.clear()


static func _move_actor(actor: UnitState, action: EnemyAction, events: Array[Dictionary]) -> void:
	var path: Array[Vector2i] = action.path.duplicate()
	if path.is_empty():
		return
	events.append({"type": &"move", "unit": actor.id, "path": path, "charge": false})
	actor.prev_cell = actor.cell
	actor.cell = path[path.size() - 1]


static func _hit(s: CombatState, action: EnemyAction, value: int, events: Array[Dictionary]) -> void:
	var target: UnitState = s.unit(action.target_id)
	if target != null:
		Rules.hurt(s, target, value, true, events)
