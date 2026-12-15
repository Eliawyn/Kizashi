class_name CombatState
extends RefCounted
## The whole fight as plain data plus its rules. The view only reads it and
## plays back the events it returns; nothing here knows about nodes.
## Nothing is random: the enemy cycles through its attack patterns in order.
##
## Turn order:
##   player turn  -> move with movement points, then End Turn
##   enemy turn   -> 1. the attack announced last turn lands
##                   2. the enemy walks toward the player
##                   3. it announces its next attack around the player
##   next turn    -> movement points refill

enum Phase { PLAYER, ENEMY, WON, LOST }
enum Pattern { PLUS, SQUARE, ROW, COLUMN }

const PATTERN_CYCLE: Array[Pattern] = [Pattern.PLUS, Pattern.SQUARE, Pattern.ROW, Pattern.COLUMN]

var grid: GridState
var player: Unit
var enemy: Unit
var turn := 1
var phase := Phase.PLAYER
## Without spells there is no way to hurt the enemy yet, so for now the
## fight is won by surviving this many turns.
var turns_to_survive := 8
var enemy_damage := 3
var enemy_steps := 2
var telegraph: Array[Vector2i] = []
var pattern_index := 0


static func new_battle(p_grid: GridState, player_start: Vector2i, enemy_start: Vector2i) -> CombatState:
	var state := CombatState.new()
	state.grid = p_grid
	state.player = Unit.new(player_start, 10, 3)
	state.enemy = Unit.new(enemy_start, 10, 0)
	state.announce_attack()
	return state


# --- Player actions -------------------------------------------------------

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


## Runs the enemy turn and starts the next player turn. Returns what happened,
## in order, for the view to animate:
##   {type = "attack", cells, hit_player, player_hp}
##   {type = "enemy_move", path}
##   {type = "announce", cells}
##   {type = "end", phase}
func end_player_turn() -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if phase != Phase.PLAYER:
		return events
	phase = Phase.ENEMY

	if not telegraph.is_empty():
		var hit_player := telegraph.has(player.pos)
		if hit_player:
			player.take_damage(enemy_damage)
		events.append({"type": "attack", "cells": telegraph.duplicate(), "hit_player": hit_player, "player_hp": player.hp})
		telegraph.clear()
	if not player.is_alive():
		phase = Phase.LOST
		events.append({"type": "end", "phase": phase})
		return events

	var path := _enemy_path()
	if not path.is_empty():
		enemy.pos = path.back()
		events.append({"type": "enemy_move", "path": path})

	if turn >= turns_to_survive:
		phase = Phase.WON
		events.append({"type": "end", "phase": phase})
		return events

	announce_attack()
	events.append({"type": "announce", "cells": telegraph.duplicate()})
	turn += 1
	player.mp = player.max_mp
	phase = Phase.PLAYER
	return events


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


func _blocked_for(unit: Unit) -> Dictionary:
	var other := enemy if unit == player else player
	return {other.pos: true}


static func _distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


# --- Copy and restore (prepares per-turn saves and rewind) ---------------

func snapshot() -> Dictionary:
	return {
		"grid": grid.to_dict(),
		"player": player.to_dict(),
		"enemy": enemy.to_dict(),
		"turn": turn,
		"phase": phase,
		"turns_to_survive": turns_to_survive,
		"enemy_damage": enemy_damage,
		"enemy_steps": enemy_steps,
		"telegraph": telegraph.duplicate(),
		"pattern_index": pattern_index,
	}


func restore(data: Dictionary) -> void:
	grid = GridState.from_dict(data["grid"])
	player = Unit.from_dict(data["player"])
	enemy = Unit.from_dict(data["enemy"])
	turn = data["turn"]
	phase = data["phase"]
	turns_to_survive = data["turns_to_survive"]
	enemy_damage = data["enemy_damage"]
	enemy_steps = data["enemy_steps"]
	telegraph.assign(data["telegraph"])
	pattern_index = data["pattern_index"]
