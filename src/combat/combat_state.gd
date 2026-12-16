class_name CombatState
extends RefCounted
## The whole fight as plain data plus its rules. The view only reads it and
## plays back the events it returns; nothing here knows about nodes.
## Nothing is random: spells always hit in range, and every enemy kind
## follows fixed rules (see EnemyData for what each kind does).
##
## Turn order:
##   player turn  -> move with movement points, cast spells with mana,
##                   then End Turn
##   enemy turn   -> 1. burn and the tile it stands on hurt the enemy
##                   2. the attack announced last turn lands (on anyone
##                      standing there, the enemy included; a charger
##                      rushes along its line instead)
##                   3. the enemy moves (toward the player, or to line up,
##                      or to keep its distance, depending on its kind)
##                   4. it announces its next attack aimed at the player,
##                      or at where it last saw them if they hide in steam
##                      (a bomber's bomb lands one turn later still:
##                      `telegraph_later`)
##                   5. tiles burn down: each loses a turn
##   next turn    -> movement points and mana refill, cooldowns tick down,
##                   then burn and the tile you stand on hurt you
##
## Ground tiles (one per cell):
##   fire   no damage of its own: whoever walks through it or starts a
##          turn on it starts burning (2 turns, refreshed, not stacked)
##   water  a puddle: harmless, but a fire spell turns it into steam
##   steam  fire + water, in either order: 2 damage when it bursts, then
##          1 damage when walked through or stood on at turn start; blocks the line of sight of spells, and the
##          enemy cannot see a player standing in it
##
## Ultimate: its own slot (index ULTIMATE), no mana, no cooldown. It
## unlocks once the elements it asks for (its `charge`, e.g. one fire and
## one water) have been cast, in any order. Casting it empties the charge;
## each fight starts empty.
##
## Passives: each equipped spell's passive applies while it is in a slot.
## Armor lowers the damage the player takes (some only next to the enemy),
## but never below 1; fragility raises it.
##
## Events returned for the view, in order:
##   {type = "cast", spell, cells}           a spell goes off on these cells
##   {type = "move", path}                   the player walks (or jumps:
##                                           a one-tile path)
##   {type = "attack", cells}                the announced enemy attack lands
##   {type = "damage", who, amount, hp, source}
##                                           who = "player" or "enemy";
##                                           source = "spell", "attack",
##                                           "fire", "steam", "burn",
##                                           "collision", "slam"
##   {type = "status", who, status, turns}   turns = 0 when it wears off
##   {type = "ground", cell, kind, turns}    kind = &"" when it clears
##   {type = "steam", cells}                 fire and water just met here
##   {type = "push", who, path, collided}    a unit slides along path
##   {type = "enemy_move", path}
##   {type = "announce", cells, later}    later = bomb cells landing in 2
##                                           enemy turns
##   {type = "end", phase}                   fight won or lost
##
## Spells never hurt the caster unless their data says so (hits_caster),
## and never leave a tile under the caster.

enum Phase { PLAYER, ENEMY, WON, LOST }
enum Pattern { PLUS, SQUARE, ROW, COLUMN }

const PATTERN_CYCLE: Array[Pattern] = [Pattern.PLUS, Pattern.SQUARE, Pattern.ROW, Pattern.COLUMN]
## Slot index of the ultimate spell (the equipped spells are 0, 1, 2).
const ULTIMATE := 100
## Longest charge of a charger.
const CHARGE_LENGTH := 5
## Damage a charger takes when it slams into a rock or wall.
const SLAM_DAMAGE := 2

const FIRE := &"fire"
const WATER := &"water"
const STEAM := &"steam"
const BURN := &"burn"
## Tiles paths go around.
const HAZARDS := [FIRE, STEAM]
## Damage for walking through or starting a turn on steam. Fire deals no
## damage of its own: it sets you on fire (burn).
const GROUND_DAMAGE := {STEAM: 1}
## Burn turns given by touching fire (refreshed, never stacked).
const FIRE_BURN_TURNS := 2
## Damage when steam appears on a unit's tile.
const STEAM_BURST_DAMAGE := 2
const STEAM_TURNS := 2
## Burn damage at the start of each of the burning unit's turns.
const BURN_DAMAGE := 1

var grid: GridState
var player: Unit
var enemy: Unit
var spells: Array[SpellData] = []
## Turns left before each equipped spell can be cast again.
var cooldowns: Array[int] = []
var turn := 1
var phase := Phase.PLAYER
var enemy_kind := EnemyData.Kind.BRUTE
var enemy_damage := 3
var enemy_steps := 2
## The enemy's attacks only reach this far from it: keeping your distance
## is what ranged spells buy.
var enemy_reach := 3
## Cells hit at the end of the next player turn.
var telegraph: Array[Vector2i] = []
## Cells hit one enemy turn after that (a bomber's bomb in flight).
var telegraph_later: Array[Vector2i] = []
## Direction of an archer's shot or a charger's charge.
var aim_dir := Vector2i.ZERO
var pattern_index := 0
## Cell -> {kind: StringName, turns: int}.
var ground: Dictionary = {}
## Element -> number of spells of that element cast this fight.
var elements_cast: Dictionary = {}
## The ultimate spell (null = none) and the elements cast toward it since
## it was last cast: element -> count.
var ultimate: SpellData
var charge: Dictionary = {}
## Where the enemy last saw the player (they hide in steam).
var last_seen := Vector2i.ZERO


static func new_battle(p_grid: GridState, player_start: Vector2i, enemy_start: Vector2i, p_spells: Array[SpellData] = [], p_enemy: EnemyData = null, p_ultimate: SpellData = null) -> CombatState:
	var state := CombatState.new()
	state.grid = p_grid
	state.player = Unit.new(player_start, 10, 3, 4)
	state.enemy = Unit.new(enemy_start, 12, 0, 0)
	if p_enemy != null:
		state.enemy = Unit.new(enemy_start, p_enemy.max_hp, 0, 0)
		state.enemy_kind = p_enemy.kind
		state.enemy_damage = p_enemy.damage
		state.enemy_steps = p_enemy.steps
		state.enemy_reach = p_enemy.reach
	state.ultimate = p_ultimate
	state.spells = p_spells.duplicate()
	for i in state.spells.size():
		state.cooldowns.append(0)
	state.last_seen = player_start
	state.announce_attack()
	return state


func is_over() -> bool:
	return phase == Phase.WON or phase == Phase.LOST


# --- Ground ---------------------------------------------------------------

func ground_at(cell: Vector2i) -> StringName:
	return ground[cell]["kind"] if ground.has(cell) else &""


func ground_turns_at(cell: Vector2i) -> int:
	return ground[cell]["turns"] if ground.has(cell) else 0


func _hazards() -> Dictionary:
	var cells := {}
	for cell: Vector2i in ground:
		if HAZARDS.has(ground[cell]["kind"]):
			cells[cell] = true
	return cells


func _set_ground(cell: Vector2i, kind: StringName, turns: int, events: Array[Dictionary]) -> void:
	if kind == &"":
		if not ground.has(cell):
			return
		ground.erase(cell)
	else:
		ground[cell] = {"kind": kind, "turns": turns}
	events.append({"type": "ground", "cell": cell, "kind": kind, "turns": turns})


## A spell of `element` touches `cell`, maybe leaving `leaves` there.
## Returns true when fire and water met and made steam.
func _touch_ground(cell: Vector2i, element: StringName, leaves: StringName, turns: int, events: Array[Dictionary]) -> bool:
	var here := ground_at(cell)
	var opposite := {FIRE: WATER, WATER: FIRE}
	if element != &"" and here == opposite.get(element, &"x"):
		_set_ground(cell, STEAM, STEAM_TURNS, events)
		return true
	if leaves != &"" and here != STEAM:
		_set_ground(cell, leaves, turns, events)
	return false


## Walking along `path`: fire crossed sets the unit burning, steam
## crossed hurts once (however many tiles).
func _walk_hazards(unit: Unit, path: Array[Vector2i], events: Array[Dictionary]) -> void:
	var worst := 0
	var source := ""
	var fire := false
	for cell in path:
		var kind := ground_at(cell)
		fire = fire or kind == FIRE
		if GROUND_DAMAGE.has(kind) and GROUND_DAMAGE[kind] > worst:
			worst = GROUND_DAMAGE[kind]
			source = String(kind)
	if worst > 0:
		_damage(unit, worst, source, events)
	if fire:
		_ignite(unit, events)


## Burn for FIRE_BURN_TURNS, or keep a longer burn already there.
func _ignite(unit: Unit, events: Array[Dictionary]) -> void:
	if not unit.is_alive() or unit.statuses.get(BURN, 0) >= FIRE_BURN_TURNS:
		return
	unit.statuses[BURN] = FIRE_BURN_TURNS
	events.append({"type": "status", "who": _name(unit), "status": BURN, "turns": FIRE_BURN_TURNS})


## Start of `unit`'s turn: fire under it sets it burning, burn ticks,
## then steam under it hurts.
func _start_of_turn(unit: Unit, events: Array[Dictionary]) -> void:
	if ground_at(unit.pos) == FIRE:
		_ignite(unit, events)
	if unit.has_status(BURN):
		_damage(unit, BURN_DAMAGE, "burn", events)
		unit.statuses[BURN] -= 1
		if unit.statuses[BURN] <= 0:
			unit.statuses.erase(BURN)
			events.append({"type": "status", "who": _name(unit), "status": BURN, "turns": 0})
		else:
			events.append({"type": "status", "who": _name(unit), "status": BURN, "turns": unit.statuses[BURN]})
	var kind := ground_at(unit.pos)
	if GROUND_DAMAGE.has(kind):
		_damage(unit, GROUND_DAMAGE[kind], String(kind), events)


func _burn_down_ground(events: Array[Dictionary]) -> void:
	var cells := ground.keys()
	cells.sort()
	for cell: Vector2i in cells:
		var turns: int = ground[cell]["turns"] - 1
		if turns <= 0:
			_set_ground(cell, &"", 0, events)
		else:
			_set_ground(cell, ground[cell]["kind"], turns, events)


# --- Passives -------------------------------------------------------------

## Armor from equipped spells right now (contact armor only next to the
## enemy).
func player_armor() -> int:
	var armor := 0
	var in_contact := _distance(player.pos, enemy.pos) <= 1
	for spell in spells:
		if spell.passive_armor_needs_contact and not in_contact:
			continue
		armor += spell.passive_armor
	return armor


func player_fragility() -> int:
	var total := 0
	for spell in spells:
		total += spell.passive_fragility
	return total


## Damage the player would take from a hit of `amount` right now. Armor
## never brings a hit below 1.
func damage_to_player(amount: int) -> int:
	if amount <= 0:
		return 0
	return maxi(1, amount + player_fragility() - player_armor())


# --- Movement -------------------------------------------------------------

## Cells the player can move to right now, mapped to their step cost.
func reachable_for_player() -> Dictionary:
	if phase != Phase.PLAYER:
		return {}
	return grid.reachable(player.pos, player.mp, _blocked_for(player))


## Shortest path to `to`, going around fire and steam when that fits in
## the movement points left.
func path_for_player(to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not reachable_for_player().has(to):
		return path
	var blocked := _blocked_for(player)
	var safe := _path_around_hazards(player.pos, to, blocked)
	if not safe.is_empty() and safe.size() <= player.mp:
		return safe
	return grid.find_path(player.pos, to, blocked)


## Moves the player if `to` is reachable. Returns the events: a "move"
## then any damage from tiles walked through (empty when refused).
func move(to: Vector2i) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var path := path_for_player(to)
	if path.is_empty():
		return events
	player.mp -= path.size()
	player.pos = to
	events.append({"type": "move", "path": path})
	_walk_hazards(player, path, events)
	_check_end(events)
	return events


## Same as `move`, returning only the walked path (empty when refused).
func move_player(to: Vector2i) -> Array[Vector2i]:
	var events := move(to)
	var path: Array[Vector2i] = []
	if not events.is_empty():
		path.assign(events[0]["path"])
	return path


## Damage the player would take by moving to `to` and ending the turn
## there right away (tiles crossed, the announced attack, burn, tiles at
## the start of next turn). The state is left untouched.
func preview_move_damage(to: Vector2i) -> int:
	var saved := snapshot()
	var events: Array[Dictionary] = []
	var total := 0
	if to != player.pos:
		events = move(to)
	if to == player.pos or not events.is_empty():
		events.append_array(end_player_turn())
		for event in events:
			if event["type"] == "damage" and event["who"] == "player":
				total += event["amount"]
	restore(saved)
	return total


func _path_around_hazards(from: Vector2i, to: Vector2i, blocked: Dictionary) -> Array[Vector2i]:
	var avoid := blocked.duplicate()
	avoid.merge(_hazards())
	avoid.erase(to)
	return grid.find_path(from, to, avoid)


# --- Spells ---------------------------------------------------------------

## The spell in slot `index` (ULTIMATE for the ultimate), or null.
func spell_at(index: int) -> SpellData:
	if index == ULTIMATE:
		return ultimate
	if index < 0 or index >= spells.size():
		return null
	return spells[index]


## Why spell `index` cannot be cast now, or "" when it can.
func cast_blocker(index: int) -> String:
	var spell := spell_at(index)
	if spell == null:
		return "Empty"
	if phase != Phase.PLAYER:
		return "Wait"
	if index == ULTIMATE and not ultimate_ready():
		return "Charging"
	if turn < spell.available_from_turn:
		return "Turn %d" % spell.available_from_turn
	if index < cooldowns.size() and cooldowns[index] > 0:
		return "Ready in %d" % cooldowns[index]
	if player.mana < spell.mana_cost:
		return "No mana"
	return ""


# --- Ultimate -------------------------------------------------------------

## The ultimate's pips in order: [{element, filled}]. Two fire pips fill
## with the first and second fire spell cast, whatever came in between.
func pips() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if ultimate == null:
		return result
	var seen := {}
	for element in ultimate.charge:
		seen[element] = seen.get(element, 0) + 1
		result.append({"element": element, "filled": charge.get(element, 0) >= seen[element]})
	return result


func ultimate_ready() -> bool:
	if ultimate == null:
		return false
	for pip in pips():
		if not pip["filled"]:
			return false
	return true


## Cells spell `index` can target from where the player stands: within
## range, not a rock, and not behind steam.
func cells_in_range(index: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var spell := spell_at(index)
	for y in grid.rows:
		for x in grid.columns:
			var cell := Vector2i(x, y)
			var distance := _distance(player.pos, cell)
			if distance >= spell.min_range and distance <= spell.max_range and not grid.is_obstacle(cell) and has_line_of_sight(player.pos, cell):
				cells.append(cell)
	return cells


## False when a steam tile stands strictly between `from` and `to`.
## The line runs centre to centre; touching a corner does not block.
func has_line_of_sight(from: Vector2i, to: Vector2i) -> bool:
	var steps := maxi(absi(to.x - from.x), absi(to.y - from.y)) * 4
	if steps == 0:
		return true
	var a := Vector2(from) + Vector2(0.5, 0.5)
	var b := Vector2(to) + Vector2(0.5, 0.5)
	for i in range(1, steps):
		var point := a.lerp(b, float(i) / steps)
		var cell := Vector2i(point.floor())
		if cell != from and cell != to and ground_at(cell) == STEAM:
			return false
	return true


func can_target(index: int, target: Vector2i) -> bool:
	if cast_blocker(index) != "" or not cells_in_range(index).has(target):
		return false
	var spell := spell_at(index)
	var unit := _unit_at(target)
	if spell.needs_unit_target and unit == null:
		return false
	if spell.effect == SpellData.Effect.JUMP and (unit != null or not grid.is_walkable(target)):
		return false
	if spell.requires_target_status != &"" and (unit == null or unit == player or not unit.has_status(spell.requires_target_status)):
		return false
	return true


## Cells the spell would hit if aimed at `target`.
func area_cells(index: int, target: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for offset in spell_at(index).area:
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
	var spell := spell_at(index)
	player.mana -= spell.mana_cost
	# Cooldown 2 cast on turn 1: ready again on turn 3.
	if index < cooldowns.size():
		cooldowns[index] = spell.cooldown
	if index == ULTIMATE:
		charge.clear()
	elif spell.element != &"":
		elements_cast[spell.element] = elements_cast.get(spell.element, 0) + 1
		charge[spell.element] = charge.get(spell.element, 0) + 1
	var cells := area_cells(index, target)
	events.append({"type": "cast", "spell": index, "cells": cells})
	match spell.effect:
		SpellData.Effect.DAMAGE:
			for unit in [player, enemy]:
				if unit == player and not spell.hits_caster:
					continue
				if cells.has(unit.pos):
					_damage(unit, spell.damage, "spell", events)
					_apply_status(unit, spell, events)
		SpellData.Effect.PUSH:
			var unit := _unit_at(target)
			if unit != null:
				_push(unit, target - player.pos, spell.push_distance, spell.collision_damage, events)
				if unit == enemy:
					_reaim_from(enemy.pos, events)
		SpellData.Effect.JUMP:
			var origin := player.pos
			player.pos = target
			events.append({"type": "move", "path": [target]})
			if spell.leaves_ground != &"":
				_touch_ground(origin, spell.element, spell.leaves_ground, spell.ground_turns, events)
			_check_end(events)
			return events
	if spell.consumes_target_status and spell.requires_target_status != &"":
		var unit := _unit_at(target)
		if unit != null and unit.has_status(spell.requires_target_status):
			unit.statuses.erase(spell.requires_target_status)
			events.append({"type": "status", "who": _name(unit), "status": spell.requires_target_status, "turns": 0})
	_spell_ground(spell, cells, events)
	_check_end(events)
	return events


func _apply_status(unit: Unit, spell: SpellData, events: Array[Dictionary]) -> void:
	if spell.applies_status == &"" or spell.status_turns <= 0 or not unit.is_alive():
		return
	unit.statuses[spell.applies_status] = maxi(unit.statuses.get(spell.applies_status, 0), spell.status_turns)
	events.append({"type": "status", "who": _name(unit), "status": spell.applies_status, "turns": unit.statuses[spell.applies_status]})


## Fire and water meet, tiles are left, steam bursts on whoever stands in
## the new steam (never the caster).
func _spell_ground(spell: SpellData, cells: Array[Vector2i], events: Array[Dictionary]) -> void:
	var steamed: Array[Vector2i] = []
	for cell in cells:
		var leaves := spell.leaves_ground if cell != player.pos else &""
		if _touch_ground(cell, spell.element, leaves, spell.ground_turns, events):
			steamed.append(cell)
	if steamed.is_empty():
		return
	events.append({"type": "steam", "cells": steamed})
	if steamed.has(enemy.pos) and enemy.is_alive():
		_damage(enemy, STEAM_BURST_DAMAGE, "steam", events)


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
## Tiles slid through hurt as if walked.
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
	_walk_hazards(unit, path, events)
	if collided:
		_damage(unit, collision_damage, "collision", events)


# --- End of turn ----------------------------------------------------------

## Runs the enemy turn and starts the next player turn.
func end_player_turn() -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if phase != Phase.PLAYER:
		return events
	phase = Phase.ENEMY

	_start_of_turn(enemy, events)
	if _check_end(events):
		return events

	if not telegraph.is_empty():
		events.append({"type": "attack", "cells": telegraph.duplicate()})
		if enemy_kind == EnemyData.Kind.CHARGER:
			_charge(events)
		else:
			for unit in [player, enemy]:
				if telegraph.has(unit.pos):
					_damage(unit, enemy_damage, "attack", events)
		telegraph.clear()
		if _check_end(events):
			return events

	if player_visible():
		last_seen = player.pos
	var path := _enemy_path()
	if not path.is_empty():
		enemy.pos = path.back()
		events.append({"type": "enemy_move", "path": path})
		_walk_hazards(enemy, path, events)
		if _check_end(events):
			return events

	announce_attack()
	events.append({"type": "announce", "cells": telegraph.duplicate(), "later": telegraph_later.duplicate()})
	_burn_down_ground(events)
	turn += 1
	player.mp = player.max_mp
	player.mana = player.max_mana
	for i in cooldowns.size():
		cooldowns[i] = maxi(0, cooldowns[i] - 1)
	phase = Phase.PLAYER
	_start_of_turn(player, events)
	_check_end(events)
	return events


func _damage(unit: Unit, amount: int, source: String, events: Array[Dictionary]) -> void:
	if unit == player:
		amount = damage_to_player(amount)
	if amount <= 0:
		return
	unit.take_damage(amount)
	events.append({"type": "damage", "who": _name(unit), "amount": amount, "hp": unit.hp, "source": source})


## Ends the fight if someone fell. The player losing wins over the enemy
## falling at the same time.
func _check_end(events: Array[Dictionary]) -> bool:
	if is_over():
		return true
	if not player.is_alive():
		phase = Phase.LOST
	elif not enemy.is_alive():
		phase = Phase.WON
	else:
		return false
	events.append({"type": "end", "phase": phase})
	return true


# --- Enemy ----------------------------------------------------------------

## The enemy cannot see a player standing in steam.
func player_visible() -> bool:
	return ground_at(player.pos) != STEAM


## Where the enemy aims and walks: the player, or where it last saw them.
func enemy_target() -> Vector2i:
	return player.pos if player_visible() else last_seen


## Announces the enemy's next attack, aimed at its target.
## Brute: the next pattern in the cycle, centred on the target, keeping
## only the cells within its reach. Archer and charger: a line from the
## enemy toward the target. Bomber: the bomb thrown last turn becomes the
## next hit, and a new 3×3 bomb is thrown at the target.
func announce_attack() -> void:
	telegraph.clear()
	match enemy_kind:
		EnemyData.Kind.ARCHER, EnemyData.Kind.CHARGER:
			aim_dir = _aim_dir(enemy.pos, enemy_target())
			telegraph.assign(_line_cells(enemy.pos, aim_dir))
		EnemyData.Kind.BOMBER:
			telegraph.assign(telegraph_later)
			telegraph_later.clear()
			for cell in pattern_cells(Pattern.SQUARE, enemy_target()):
				if grid.is_walkable(cell) and cell != enemy.pos and _distance(cell, enemy.pos) <= enemy_reach:
					telegraph_later.append(cell)
		_:
			var pattern: Pattern = PATTERN_CYCLE[pattern_index % PATTERN_CYCLE.size()]
			pattern_index += 1
			for cell in pattern_cells(pattern, enemy_target()):
				if grid.is_walkable(cell) and cell != enemy.pos and _distance(cell, enemy.pos) <= enemy_reach:
					telegraph.append(cell)


## Cells of an archer's shot or a charger's charge from `from` along
## `dir`: up to the first rock or wall (charges stop after CHARGE_LENGTH).
func _line_cells(from: Vector2i, dir: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if dir == Vector2i.ZERO:
		return cells
	var limit := CHARGE_LENGTH if enemy_kind == EnemyData.Kind.CHARGER else grid.columns + grid.rows
	var cell := from + dir
	while grid.is_walkable(cell) and cells.size() < limit:
		cells.append(cell)
		cell += dir
	return cells


## Straight toward `target` when lined up, else along the longer gap.
## Falls back to another direction when that one faces a rock or wall.
func _aim_dir(from: Vector2i, target: Vector2i) -> Vector2i:
	var delta := target - from
	var options: Array[Vector2i] = []
	if absi(delta.y) >= absi(delta.x):
		options.append(Vector2i(0, signi(delta.y)))
		options.append(Vector2i(signi(delta.x), 0))
	else:
		options.append(Vector2i(signi(delta.x), 0))
		options.append(Vector2i(0, signi(delta.y)))
	options.append_array(GridState.DIRECTIONS)
	for dir in options:
		if dir != Vector2i.ZERO and grid.is_walkable(from + dir):
			return dir
	return Vector2i.ZERO


## A pushed archer or charger keeps facing the same way: its line moves
## with it.
func _reaim_from(from: Vector2i, events: Array[Dictionary]) -> void:
	if enemy_kind != EnemyData.Kind.ARCHER and enemy_kind != EnemyData.Kind.CHARGER:
		return
	if telegraph.is_empty() or not enemy.is_alive():
		return
	telegraph.assign(_line_cells(from, aim_dir))
	events.append({"type": "announce", "cells": telegraph.duplicate(), "later": telegraph_later.duplicate()})


## The charger rushes along its announced line, stopping before the first
## unit in the way (which takes the hit). Running into a rock or wall
## hurts the charger.
func _charge(events: Array[Dictionary]) -> void:
	var path: Array[Vector2i] = []
	var hit := false
	for cell in telegraph:
		if cell == player.pos:
			hit = true
			break
		path.append(cell)
	if not path.is_empty():
		enemy.pos = path.back()
		events.append({"type": "enemy_move", "path": path})
		_walk_hazards(enemy, path, events)
	if hit:
		_damage(player, enemy_damage, "attack", events)
	elif not grid.is_walkable(enemy.pos + aim_dir):
		_damage(enemy, SLAM_DAMAGE, "slam", events)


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


## Where the enemy walks this turn (up to `enemy_steps` tiles).
func _enemy_path() -> Array[Vector2i]:
	if enemy_kind == EnemyData.Kind.BRUTE:
		return _brute_path()
	var blocked := {player.pos: true}
	var options := grid.reachable(enemy.pos, enemy_steps, blocked)
	var cells: Array = options.keys()
	cells.sort() # same choice every time on ties
	var best := enemy.pos
	var best_score := -INF
	for cell: Vector2i in cells:
		var score: float = _cell_score(cell) - float(options[cell]) * 0.5
		if score > best_score:
			best_score = score
			best = cell
	return grid.find_path(enemy.pos, best, blocked)


## How much a ranged enemy likes standing on `cell`. Archers and chargers
## want to be lined up with their target, with nothing in between;
## archers and bombers keep about 4 tiles away. Nobody likes fire or steam.
func _cell_score(cell: Vector2i) -> float:
	var target := enemy_target()
	var gap := _distance(cell, target)
	var score := 0.0
	if HAZARDS.has(ground_at(cell)):
		score -= 20.0
	match enemy_kind:
		EnemyData.Kind.ARCHER, EnemyData.Kind.CHARGER:
			var lined := _lined_up(cell, target)
			var longest := CHARGE_LENGTH if enemy_kind == EnemyData.Kind.CHARGER else 99
			if lined and gap >= 2 and gap <= longest:
				score += 100.0
			else:
				score -= mini(absi(cell.x - target.x), absi(cell.y - target.y)) * 10.0
			if enemy_kind == EnemyData.Kind.ARCHER:
				score -= absi(gap - 4) * 3.0
			else:
				score -= gap
		EnemyData.Kind.BOMBER:
			score -= absi(gap - 4) * 3.0
	return score


## Same row or column with no rock in between.
func _lined_up(from: Vector2i, to: Vector2i) -> bool:
	if from == to or (from.x != to.x and from.y != to.y):
		return false
	var dir := Vector2i(signi(to.x - from.x), signi(to.y - from.y))
	var cell := from + dir
	while cell != to:
		if not grid.is_walkable(cell):
			return false
		cell += dir
	return true


## Brute: up to `enemy_steps` tiles toward its target, stopping next to it
## and going around fire and steam when the detour costs at most 2 tiles.
func _brute_path() -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var target := enemy_target()
	if _distance(enemy.pos, target) <= 1:
		return path
	var blocked := {} if target == player.pos else {player.pos: true}
	var full := grid.find_path(enemy.pos, target, blocked)
	var safe := _path_around_hazards(enemy.pos, target, blocked)
	if not safe.is_empty() and (full.is_empty() or safe.size() <= full.size() + 2):
		full = safe
	full.pop_back() # never step onto the target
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
	var ground_copy := {}
	for cell: Vector2i in ground:
		ground_copy[cell] = ground[cell].duplicate()
	return {
		"grid": grid.to_dict(),
		"player": player.to_dict(),
		"enemy": enemy.to_dict(),
		# Spell resources are read-only data: sharing them is safe.
		"spells": spells.duplicate(),
		"cooldowns": cooldowns.duplicate(),
		"turn": turn,
		"phase": phase,
		"enemy_kind": enemy_kind,
		"enemy_damage": enemy_damage,
		"enemy_steps": enemy_steps,
		"enemy_reach": enemy_reach,
		"telegraph": telegraph.duplicate(),
		"telegraph_later": telegraph_later.duplicate(),
		"aim_dir": aim_dir,
		"ultimate": ultimate,
		"charge": charge.duplicate(),
		"pattern_index": pattern_index,
		"ground": ground_copy,
		"elements_cast": elements_cast.duplicate(),
		"last_seen": last_seen,
	}


func restore(data: Dictionary) -> void:
	grid = GridState.from_dict(data["grid"])
	player = Unit.from_dict(data["player"])
	enemy = Unit.from_dict(data["enemy"])
	spells.assign(data["spells"])
	cooldowns.assign(data["cooldowns"])
	turn = data["turn"]
	phase = data["phase"]
	enemy_kind = data["enemy_kind"]
	enemy_damage = data["enemy_damage"]
	enemy_steps = data["enemy_steps"]
	enemy_reach = data["enemy_reach"]
	telegraph.assign(data["telegraph"])
	telegraph_later.assign(data["telegraph_later"])
	aim_dir = data["aim_dir"]
	ultimate = data["ultimate"]
	charge = data["charge"].duplicate()
	pattern_index = data["pattern_index"]
	ground.clear()
	for cell: Vector2i in data["ground"]:
		ground[cell] = data["ground"][cell].duplicate()
	elements_cast = data["elements_cast"].duplicate()
	last_seen = data["last_seen"]
