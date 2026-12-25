extends RefCounted
## Décisions ennemies et prévision. L'aperçu et la vraie fin de tour passent par play_enemy_phase.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const Rules := preload("res://scripts/core/combat_rules.gd")
const EnemyAction := preload("res://scripts/core/enemy_action.gd")
const Forecast := preload("res://scripts/core/forecast.gd")
const Scenarios := preload("res://scripts/core/scenarios.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")


## Prochain tour ennemi, simulé sur une copie : l'état reçu n'est jamais modifié.
static func forecast(s: CombatState) -> Forecast:
	var result: Forecast = Forecast.new()
	result.state = s.clone()
	if not s.is_over():
		play_enemy_phase(result.state, result.actions, result.events)
	return result


## Résout la phase ennemie dans l'ordre des identifiants puis ouvre le tour suivant.
static func play_enemy_phase(s: CombatState, actions: Array[EnemyAction],
		events: Array[Dictionary]) -> void:
	var order: Array[int] = []
	for u: UnitState in s.enemies():
		order.append(u.id)
	s.revision += 1
	for id: int in order:
		var actor: UnitState = s.unit(id)
		if actor == null:
			continue
		_expire_shields(s, id, events)
		var action: EnemyAction = decide(s, actor)
		actions.append(action)
		_apply(s, actor, action, events)
		if Rules.settle(s, events):
			return
	for cell: Vector2i in s.terrain.keys():
		if s.terrain[cell] == CombatState.STEAM:
			s.terrain.erase(cell)
			events.append({"type": &"ground", "cell": cell, "kind": &""})
	if s.minions().is_empty() and not s.waves.is_empty():
		_spawn_wave(s, events)
	s.turn += 1
	s.ap = s.ap_max
	s.used_spells.clear()
	events.append({"type": &"turn", "turn": s.turn})


static func _expire_shields(s: CombatState, source: int, events: Array[Dictionary]) -> void:
	for u: UnitState in s.units:
		if u.shield_from == source:
			Rules.set_shield(u, 0, source, events)


## Fait entrer la vague suivante. Elle n'agira qu'au tour ennemi d'après.
static func _spawn_wave(s: CombatState, events: Array[Dictionary]) -> void:
	var wave: Dictionary = s.waves.pop_front()
	for entry: Dictionary in wave["units"]:
		var u: UnitState = Scenarios.make_unit(entry["id"], entry["kind"], Rules.free_cell_near(s, entry["cell"]))
		s.units.append(u)
		events.append({"type": &"spawn", "unit": u.id, "kind": u.kind, "cell": u.cell, "hp": u.hp,
			"wave": s.waves_total - s.waves.size()})


static func priority_target(s: CombatState) -> UnitState:
	var objective: UnitState = s.unit(s.objective_id)
	return objective if objective != null and objective.hp > 0 else s.hero()


static func decide(s: CombatState, actor: UnitState) -> EnemyAction:
	var target: UnitState = priority_target(s)
	match actor.kind:
		&"bec":
			if IsoGrid.manhattan(actor.cell, target.cell) <= regles.beak_range \
					and Rules.has_sight(s, actor.cell, target.cell):
				return _attack(actor, target, EnemyAction.SHOT, regles.beak_damage)
		&"cloche":
			if _can_charge(s, actor, target):
				var charge: EnemyAction = _attack(actor, target, EnemyAction.CHARGE, regles.bell_damage)
				charge.to = target.cell - (target.cell - actor.cell).sign()
				return charge
		&"encensoir":
			var ally: UnitState = _ally_to_heal(s, actor)
			if ally != null:
				var heal: EnemyAction = _towards(actor, ally, EnemyAction.HEAL)
				heal.amount = mini(regles.censer_heal, ally.hp_max - ally.hp)
				return heal
			if IsoGrid.manhattan(actor.cell, target.cell) == 1:
				return _attack(actor, target, EnemyAction.STRIKE, regles.censer_damage)
		&"crabe":
			if IsoGrid.manhattan(actor.cell, target.cell) == 1:
				var behind: Vector2i = target.cell + (target.cell - actor.cell)
				var free: bool = Rules.is_walkable(s, behind)
				var push: EnemyAction = _attack(actor, target, EnemyAction.PUSH,
					regles.crab_damage + (0 if free else regles.crab_wall_damage))
				if free:
					push.push_to = behind
				return push
		&"heron":
			if actor.mark != IsoGrid.INVALID:
				return _strike_zone(s, actor, EnemyAction.SLAM, regles.heron_damage)
			if IsoGrid.manhattan(actor.cell, target.cell) <= regles.heron_range:
				return _aim(actor, target, [target.cell])
		&"lotus":
			var friend: UnitState = _ally_to_shield(s, actor)
			if friend != null:
				var cover: EnemyAction = _towards(actor, friend, EnemyAction.SHIELD)
				cover.amount = regles.lotus_shield
				return cover
			if IsoGrid.manhattan(actor.cell, target.cell) == 1:
				return _attack(actor, target, EnemyAction.STRIKE, regles.lotus_damage)
		CombatState.GUARDIAN:
			if s.is_sealed(actor):
				return _base(actor, EnemyAction.SEALED)
			var next: Array[Vector2i] = Rules.cross(target.cell, regles.guardian_arm)
			if actor.mark == IsoGrid.INVALID:
				return _aim(actor, target, next)
			var cross: EnemyAction = _strike_zone(s, actor, EnemyAction.CROSS, regles.guardian_damage)
			cross.aimed = next
			return cross
	return _advance(s, actor, target)


static func _can_charge(s: CombatState, actor: UnitState, target: UnitState) -> bool:
	if not Rules.is_cardinal(actor.cell, target.cell):
		return false
	if IsoGrid.manhattan(actor.cell, target.cell) > regles.bell_range:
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


static func _ally_to_shield(s: CombatState, actor: UnitState) -> UnitState:
	var best: UnitState = null
	for ally: UnitState in s.enemies():
		if ally.id != actor.id and IsoGrid.manhattan(actor.cell, ally.cell) <= regles.lotus_range \
				and (best == null or ally.hp < best.hp):
			best = ally
	return best


static func _aim(actor: UnitState, target: UnitState, cells: Array[Vector2i]) -> EnemyAction:
	var action: EnemyAction = _base(actor, EnemyAction.MARK)
	action.target_id = target.id
	action.target_name = target.display_name()
	action.target_cell = target.cell
	action.aimed = cells
	return action


## Frappe les cases déjà marquées, occupées ou non. `amount` est le dégât réel sur l'héroïne.
static func _strike_zone(s: CombatState, actor: UnitState, type: StringName, value: int) -> EnemyAction:
	var action: EnemyAction = _base(actor, type)
	action.target_cell = actor.mark
	action.line = Rules.posed_zone(actor)
	var hero: UnitState = s.hero()
	if hero.cell in action.line:
		action.target_id = hero.id
		action.target_name = hero.display_name()
		action.amount = Rules.damage_after_resistance(hero, value, true)
	return action


## Une frappe de zone touche tout le camp de l'héroïne présent, jamais les autres ennemis.
static func _hit_zone(s: CombatState, action: EnemyAction, value: int, events: Array[Dictionary]) -> void:
	events.append({"type": &"zone", "unit": action.unit_id, "cells": action.line})
	for u: UnitState in s.units.duplicate():
		if u.team == UnitState.TEAM_HERO and u.hp > 0 and u.cell in action.line:
			Rules.hurt(s, u, value, true, events)


static func _advance(s: CombatState, actor: UnitState, target: UnitState) -> EnemyAction:
	var goals: Array[Vector2i] = []
	for dir: Vector2i in Rules.DIRECTIONS:
		if Rules.is_walkable(s, target.cell + dir):
			goals.append(target.cell + dir)
	var action: EnemyAction = _base(actor, EnemyAction.WAIT)
	if IsoGrid.manhattan(actor.cell, target.cell) == 1:
		return action
	var path: Array[Vector2i] = Rules.path_to(s, actor.cell, goals)
	if path.is_empty():
		return action
	action.type = EnemyAction.STEP
	action.to = path[0]
	action.target_id = target.id
	action.target_name = target.display_name()
	action.target_cell = target.cell
	return action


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
	action.amount = Rules.damage_after_resistance(target, value, true)
	return action


static func _apply(s: CombatState, actor: UnitState, action: EnemyAction,
		events: Array[Dictionary]) -> void:
	match action.type:
		EnemyAction.STEP:
			var path: Array[Vector2i] = [action.to]
			events.append({"type": &"move", "unit": actor.id, "path": path, "charge": false})
			actor.cell = action.to
		EnemyAction.SHOT:
			events.append({"type": &"shot", "unit": actor.id, "from": action.from, "to": action.target_cell})
			_hit(s, action, regles.beak_damage, events)
		EnemyAction.CHARGE:
			if action.to != action.from:
				var run: Array[Vector2i] = Rules.cells_between(action.from, action.target_cell)
				events.append({"type": &"move", "unit": actor.id, "path": run, "charge": true})
				actor.cell = action.to
			events.append({"type": &"strike", "unit": actor.id, "from": action.to, "to": action.target_cell})
			_hit(s, action, regles.bell_damage, events)
		EnemyAction.STRIKE:
			events.append({"type": &"strike", "unit": actor.id, "from": action.to, "to": action.target_cell})
			_hit(s, action, regles.lotus_damage if actor.kind == &"lotus" else regles.censer_damage, events)
		EnemyAction.HEAL:
			var ally: UnitState = s.unit(action.target_id)
			ally.hp = mini(ally.hp_max, ally.hp + regles.censer_heal)
			events.append({"type": &"heal", "unit": ally.id, "source": actor.id,
				"amount": action.amount, "hp": ally.hp})
		EnemyAction.PUSH:
			events.append({"type": &"strike", "unit": actor.id, "from": action.to, "to": action.target_cell})
			var pushed: UnitState = s.unit(action.target_id)
			_hit(s, action, regles.crab_damage + (0 if action.push_to != IsoGrid.INVALID else regles.crab_wall_damage), events)
			if action.push_to != IsoGrid.INVALID and pushed.hp > 0:
				pushed.cell = action.push_to
				events.append({"type": &"push", "unit": pushed.id, "source": actor.id, "cell": action.push_to})
		EnemyAction.MARK:
			_pose(actor, action, events)
		EnemyAction.SLAM:
			actor.mark = IsoGrid.INVALID
			_hit_zone(s, action, regles.heron_damage, events)
		EnemyAction.CROSS:
			actor.mark = IsoGrid.INVALID
			_hit_zone(s, action, regles.guardian_damage, events)
			if s.hero().hp > 0:
				_pose(actor, action, events)
		EnemyAction.SHIELD:
			Rules.set_shield(s.unit(action.target_id), action.amount, actor.id, events)
		EnemyAction.WAIT, EnemyAction.SEALED:
			events.append({"type": &"wait", "unit": actor.id})


static func _pose(actor: UnitState, action: EnemyAction, events: Array[Dictionary]) -> void:
	actor.mark = action.aimed[0]
	events.append({"type": &"mark", "unit": actor.id, "cells": action.aimed})


static func _hit(s: CombatState, action: EnemyAction, value: int, events: Array[Dictionary]) -> void:
	Rules.hurt(s, s.unit(action.target_id), value, true, events)
