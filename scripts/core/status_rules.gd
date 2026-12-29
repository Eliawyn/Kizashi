extends RefCounted
## Poison, brûlure et gel. Une pulsation à la fin de l'activation du porteur.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const Rules := preload("res://scripts/core/combat_rules.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")

const POISON: StringName = &"poison"
const BURN: StringName = &"brulure"
const FREEZE: StringName = &"gel"


static func apply(s: CombatState, target: UnitState, kind: StringName, power: int, turns: int,
		source: int, events: Array[Dictionary]) -> void:
	if target == null or target.hp <= 0:
		return
	if s.is_sealed(target):
		return
	if kind == BURN and target.freeze > 0:
		_clear(target, FREEZE, events)
		return
	if kind == FREEZE and target.burn_left > 0:
		_clear(target, BURN, events)
		return
	if kind == POISON:
		target.poison = maxi(target.poison, power)
		target.poison_left = maxi(target.poison_left, turns)
	elif kind == BURN:
		target.burn = maxi(target.burn, power)
		target.burn_left = maxi(target.burn_left, turns)
	elif kind == FREEZE:
		target.freeze = maxi(target.freeze, power)
		target.freeze_left = turns
	target.status_source = source
	events.append({"type": &"status", "unit": target.id, "kind": kind, "power": power, "left": turns})


static func extinguish(target: UnitState, events: Array[Dictionary]) -> void:
	if target != null and target.burn_left > 0:
		_clear(target, BURN, events)


static func pulse(s: CombatState, actor: UnitState, events: Array[Dictionary]) -> void:
	if actor == null or actor.hp <= 0:
		return
	if actor.status_tick == s.turn and actor.status_phase == s.phase:
		return
	actor.status_tick = s.turn
	actor.status_phase = s.phase
	if actor.poison_left > 0:
		Rules.hurt(s, actor, actor.poison, false, events, true)
		actor.poison_left -= 1
		if actor.poison_left <= 0:
			actor.poison = 0
		if actor.hp <= 0:
			return
	if actor.burn_left > 0:
		Rules.hurt(s, actor, actor.burn, false, events, true)
		actor.burn_left -= 1
		if actor.burn_left <= 0:
			actor.burn = 0
		if actor.hp <= 0:
			return
	if actor.freeze_left > 0:
		Rules.hurt(s, actor, actor.freeze, false, events, true)
		actor.freeze_left -= 1
		if actor.freeze_left <= 0:
			actor.freeze = 0


static func freeze_mp(actor: UnitState) -> int:
	if actor == null or actor.freeze_left <= 0 or actor.kind == CombatState.GUARDIAN:
		return 0
	return 1


static func _clear(target: UnitState, kind: StringName, events: Array[Dictionary]) -> void:
	if kind == BURN:
		target.burn = 0
		target.burn_left = 0
	elif kind == FREEZE:
		target.freeze = 0
		target.freeze_left = 0
	elif kind == POISON:
		target.poison = 0
		target.poison_left = 0
	events.append({"type": &"status", "unit": target.id, "kind": kind, "power": 0, "left": 0})
