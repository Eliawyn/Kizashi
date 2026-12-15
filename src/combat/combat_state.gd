class_name CombatState
extends RefCounted
## The whole fight as plain data plus its rules. The view only reads it and
## plays back the events it returns; nothing here knows about nodes.
## Nothing is random: spells always hit in range, and the enemy cycles
## through its attack patterns in order.
##
## Turn order:
##   player turn  -> move with movement points, cast spells with mana,
##                   then End Turn
##   enemy turn   -> 1. the attack announced last turn lands (on anyone
##                      standing there, the enemy included)
##                   2. the enemy walks toward the player
##                   3. it announces its next attack around the player
##   next turn    -> movement points and mana refill, cooldowns tick down
##
## Events returned for the view, in order:
##   {type = "cast", spell, cells}           a spell goes off on these cells
##   {type = "attack", cells}                the announced enemy attack lands
##   {type = "damage", who, amount, hp}      who = "player" or "enemy"
##   {type = "push", who, path, collided}    a unit slides along path
##   {type = "enemy_move", path}
##   {type = "announce", cells}
##   {type = "end", phase}                   fight won or lost
##
## Spells never hurt the caster unless their data says so (hits_caster).

enum Phase { PLAYER, ENEMY, WON, LOST }
enum Pattern { PLUS, SQUARE, ROW, COLUMN }

const PATTERN_CYCLE: Array[Pattern] = [Pattern.PLUS, Pattern.SQUARE, Pattern.ROW, Pattern.COLUMN]

var grid: GridState
var player: Unit
var enemy: Unit
var spells: Array[SpellData] = []
## Turns left before each equipped spell can be cast again.
var cooldowns: Array[int] = []
var turn := 1
var phase := Phase.PLAYER
var enemy_damage := 3
var enemy_steps := 2
var telegraph: Array[Vector2i] = []
var pattern_index := 0


static func new_battle(p_grid: GridState, player_start: Vector2i, enemy_start: Vector2i, p_spells: Array[SpellData] = []) -> CombatState:
	var state := CombatState.new()
	state.grid = p_grid
	state.player = Unit.new(player_start, 10, 3, 4)
	state.enemy = Unit.new(enemy_start, 12, 0, 0)
	state.spells = p_spells.duplicate()
	for i in state.spells.size():
		state.cooldowns.append(0)
	state.announce_attack()
	return state


func is_over() -> bool:
	return phase == Phase.WON or phase == Phase.LOST


# --- Movement -------------------------------------------------------------

## Cells the player can move to right now, mapped to their step cost.
func reachable_for_player() -> Dictionary:
	if phase != Phase.PLAYER:
		return {}
	return grid.reachable(player.pos, player.mp, _blocked_for(player))


func path_for_player(to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not reachable_for_player().has(to):
		return path
	return grid.find_path(player.pos, to, _blocked_for(player))


## Moves the player if `to` is reachable. Returns the walked path (empty when
## the move is refused).
func move_player(to: Vector2i) -> Array[Vector2i]:
	var path := path_for_player(to)
	if path.is_empty():
		return path
	player.mp -= path.size()
	player.pos = to
	return path


# --- Spells ---------------------------------------------------------------

## Why spell `index` cannot be cast now, or "" when it can.
func cast_blocker(index: int) -> String:
	if index < 0 or index >= spells.size():
		return "Empty"
	var spell := spells[index]
	if phase != Phase.PLAYER:
		return "Wait"
	if turn < spell.available_from_turn:
		return "Turn %d" % spell.available_from_turn
	if cooldowns[index] > 0:
		return "Ready in %d" % cooldowns[index]
	if player.mana < spell.mana_cost:
		return "No mana"
	return ""


## Cells spell `index` can target from where the player stands.
func cells_in_range(index: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var spell := spells[index]
	for y in grid.rows:
		for x in grid.columns:
			var cell := Vector2i(x, y)
			var distance := _distance(player.pos, cell)
			if distance >= spell.min_range and distance <= spell.max_range and not grid.is_obstacle(cell):
				cells.append(cell)
	return cells


func can_target(index: int, target: Vector2i) -> bool:
	if cast_blocker(index) != "" or not cells_in_range(index).has(target):
		return false
	if spells[index].needs_unit_target and _unit_at(target) == null:
		return false
	return true


## Cells the spell would hit if aimed at `target`.
func area_cells(index: int, target: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for offset in spells[index].area:
		var cell := target + offset
		if grid.is_inside(cell) and not grid.is_obstacle(cell):
			cells.append(cell)
	return cells


## Casts spell `index` on `target`. Returns the events, or an empty array
## when the cast is refused.
func cast(index: int, target: Vector2i) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if not can_target(index, target):
		return events
	var spell := spells[index]
	player.mana -= spell.mana_cost
	# Cooldown 2 cast on turn 1: ready again on turn 3.
	cooldowns[index] = spell.cooldown
	var cells := area_cells(index, target)
	events.append({"type": "cast", "spell": index, "cells": cells})
	match spell.effect:
		SpellData.Effect.DAMAGE:
			for unit in [player, enemy]:
				if unit == player and not spell.hits_caster:
					continue
				if cells.has(unit.pos):
					_damage(unit, spell.damage, events)
		SpellData.Effect.PUSH:
			var unit := _unit_at(target)
			if unit != null:
				_push(unit, target - player.pos, spell.push_distance, spell.collision_damage, events)
	_check_end(events)
	return events


## What casting spell `index` on `target` would do, without doing it: the
## same events `cast` would return (empty when the cast is refused).
func preview_cast(index: int, target: Vector2i) -> Array[Dictionary]:
	if not can_target(index, target):
		return []
	var saved := snapshot()
	var events := cast(index, target)
	restore(saved)
	return events


## Slides `unit` up to `distance` tiles along `direction` (one step at a
## time). Stopping early on a wall, rock or unit deals `collision_damage`.
func _push(unit: Unit, direction: Vector2i, distance: int, collision_damage: int, events: Array[Dictionary]) -> void:
	var step := Vector2i(signi(direction.x), signi(direction.y))
	var path: Array[Vector2i] = []
	var collided := false
	for i in distance:
		var next := unit.pos + step
		if not grid.is_walkable(next) or _unit_at(next) != null:
			collided = true
			break
		unit.pos = next
		path.append(next)
	events.append({"type": "push", "who": _name(unit), "path": path, "collided": collided})
	if collided:
		_damage(unit, collision_damage, events)


# --- End of turn ----------------------------------------------------------

## Runs the enemy turn and starts the next player turn.
func end_player_turn() -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if phase != Phase.PLAYER:
		return events
	phase = Phase.ENEMY

	if not telegraph.is_empty():
		events.append({"type": "attack", "cells": telegraph.duplicate()})
		for unit in [player, enemy]:
			if telegraph.has(unit.pos):
				_damage(unit, enemy_damage, events)
		telegraph.clear()
		if _check_end(events):
			return events

	var path := _enemy_path()
	if not path.is_empty():
		enemy.pos = path.back()
		events.append({"type": "enemy_move", "path": path})

	announce_attack()
	events.append({"type": "announce", "cells": telegraph.duplicate()})
	turn += 1
	player.mp = player.max_mp
	player.mana = player.max_mana
	for i in cooldowns.size():
		cooldowns[i] = maxi(0, cooldowns[i] - 1)
	phase = Phase.PLAYER
	return events


func _damage(unit: Unit, amount: int, events: Array[Dictionary]) -> void:
	if amount <= 0:
		return
	unit.take_damage(amount)
	events.append({"type": "damage", "who": _name(unit), "amount": amount, "hp": unit.hp})


## Ends the fight if someone fell. The player losing wins over the enemy
## falling at the same time.
func _check_end(events: Array[Dictionary]) -> bool:
	if not player.is_alive():
		phase = Phase.LOST
	elif not enemy.is_alive():
		phase = Phase.WON
	else:
		return false
	events.append({"type": "end", "phase": phase})
	return true


# --- Enemy ----------------------------------------------------------------

## Picks the next pattern in the cycle and centres it on the player.
func announce_attack() -> void:
	var pattern: Pattern = PATTERN_CYCLE[pattern_index % PATTERN_CYCLE.size()]
	pattern_index += 1
	telegraph.clear()
	for cell in pattern_cells(pattern, player.pos):
		if grid.is_walkable(cell) and cell != enemy.pos:
			telegraph.append(cell)


func pattern_cells(pattern: Pattern, center: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	match pattern:
		Pattern.PLUS:
			cells.append(center)
			for dir in GridState.DIRECTIONS:
				cells.append(center + dir)
		Pattern.SQUARE:
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					cells.append(center + Vector2i(dx, dy))
		Pattern.ROW:
			for x in grid.columns:
				cells.append(Vector2i(x, center.y))
		Pattern.COLUMN:
			for y in grid.rows:
				cells.append(Vector2i(center.x, y))
	return cells


## Up to `enemy_steps` tiles toward the player, stopping next to them.
func _enemy_path() -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if _distance(enemy.pos, player.pos) <= 1:
		return path
	var full := grid.find_path(enemy.pos, player.pos)
	full.pop_back() # never step onto the player
	for i in mini(enemy_steps, full.size()):
		path.append(full[i])
	return path


# --- Helpers --------------------------------------------------------------

func _unit_at(cell: Vector2i) -> Unit:
	if player.pos == cell:
		return player
	if enemy.pos == cell:
		return enemy
	return null


func _name(unit: Unit) -> String:
	return "player" if unit == player else "enemy"


func _blocked_for(unit: Unit) -> Dictionary:
	var other := enemy if unit == player else player
	return {other.pos: true}


static func _distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


# --- Copy and restore (prepares per-turn saves and rewind) ---------------

func snapshot() -> Dictionary:
	var spell_paths: Array[String] = []
	for spell in spells:
		spell_paths.append(spell.resource_path)
	return {
		"grid": grid.to_dict(),
		"player": player.to_dict(),
		"enemy": enemy.to_dict(),
		"spells": spell_paths,
		"cooldowns": cooldowns.duplicate(),
		"turn": turn,
		"phase": phase,
		"enemy_damage": enemy_damage,
		"enemy_steps": enemy_steps,
		"telegraph": telegraph.duplicate(),
		"pattern_index": pattern_index,
	}


func restore(data: Dictionary) -> void:
	grid = GridState.from_dict(data["grid"])
	player = Unit.from_dict(data["player"])
	enemy = Unit.from_dict(data["enemy"])
	spells.clear()
	for path: String in data["spells"]:
		spells.append(load(path))
	cooldowns.assign(data["cooldowns"])
	turn = data["turn"]
	phase = data["phase"]
	enemy_damage = data["enemy_damage"]
	enemy_steps = data["enemy_steps"]
	telegraph.assign(data["telegraph"])
	pattern_index = data["pattern_index"]
