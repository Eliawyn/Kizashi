extends SceneTree
## Run: Godot --headless --path . --script res://tests/test_combat_state.gd

var _failures := 0


func _initialize() -> void:
	_test_start_has_announced_attack()
	_test_movement_points()
	_test_attack_hits_when_standing_still()
	_test_attack_misses_after_dodging()
	_test_enemy_walks_toward_player()
	_test_win_by_killing()
	_test_mana_and_range()
	_test_turn_and_cooldown_conditions()
	_test_area_hits_everyone()
	_test_preview_changes_nothing()
	_test_push()
	_test_enemy_hit_by_own_attack()
	_test_lose_at_zero_hp()
	_test_snapshot_restore()
	_test_enemy_reach()
	_test_elements_counted()
	_test_burn_and_target_condition()
	_test_fire_tile()
	_test_paths_avoid_fire()
	_test_steam_both_orders()
	_test_steam_blocks_sight()
	_test_steam_hides_player()
	_test_passives()
	_test_move_preview()
	_test_jump()
	_test_spell_files()
	_test_archer()
	_test_charger_hits_and_slams()
	_test_charger_pushed_keeps_facing()
	_test_bomber_two_turn_delay()
	_test_enemy_files()
	_test_ultimate_pips()
	if _failures == 0:
		print("test_combat_state: all passed")
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)


## Rule tests build their spells here, so balance changes in data/spells
## do not break them.
func _spell(id: StringName, fields: Dictionary) -> SpellData:
	var spell := SpellData.new()
	spell.id = id
	spell.display_name = String(id)
	for key: String in fields:
		spell.set(key, fields[key])
	return spell


const PLUS_AREA: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


func _strike() -> SpellData:
	return _spell(&"strike", {"mana_cost": 2, "min_range": 1, "max_range": 3, "damage": 3})


func _burst() -> SpellData:
	return _spell(&"burst", {"role": SpellData.Role.AREA, "mana_cost": 3, "cooldown": 1, "available_from_turn": 3, "min_range": 1, "max_range": 3, "area": PLUS_AREA, "damage": 3})


func _pusher() -> SpellData:
	return _spell(&"push", {"role": SpellData.Role.PLACEMENT, "mana_cost": 1, "cooldown": 2, "min_range": 1, "max_range": 1, "needs_unit_target": true, "effect": SpellData.Effect.PUSH, "push_distance": 2, "collision_damage": 2})


## A fight where the enemy reaches the whole grid, as in milestones 2-3.
func _battle(spells: Array[SpellData] = []) -> CombatState:
	if spells.is_empty():
		spells = [_strike(), _burst(), _pusher()]
	var obstacles: Array[Vector2i] = [Vector2i(1, 2), Vector2i(3, 4)]
	var s := CombatState.new_battle(GridState.new(5, 7, obstacles), Vector2i(2, 6), Vector2i(2, 0), spells)
	s.enemy_reach = 99
	s.pattern_index = 0
	s.announce_attack()
	return s


func _damage_by(events: Array[Dictionary], who: String) -> int:
	var total := 0
	for e in events:
		if e["type"] == "damage" and e["who"] == who:
			total += e["amount"]
	return total

const STRIKE := 0
const BURST := 1
const PUSH := 2


func _test_start_has_announced_attack() -> void:
	var s := _battle()
	_check(s.phase == CombatState.Phase.PLAYER, "fight starts on the player turn")
	_check(s.telegraph.has(Vector2i(2, 6)), "first attack is announced on the player: %s" % [s.telegraph])


func _test_movement_points() -> void:
	var s := _battle()
	var reach := s.reachable_for_player()
	_check(reach.has(Vector2i(2, 3)), "3 tiles up is reachable with 3 MP")
	_check(not reach.has(Vector2i(2, 2)), "4 tiles up is out of reach")
	_check(s.move_player(Vector2i(2, 2)).is_empty(), "moving out of reach is refused")
	_check(s.move_player(Vector2i(2, 5)).size() == 1, "1-step move works")
	_check(s.player.mp == 2, "1 MP spent, 2 left")
	_check(s.move_player(Vector2i(2, 2)).is_empty(), "3 more tiles is now too far")
	_check(s.move_player(Vector2i(0, 5)).size() == 2, "2-step move uses the rest")
	_check(s.player.mp == 0 and s.reachable_for_player().size() == 1, "no MP left, only current cell")


func _test_attack_hits_when_standing_still() -> void:
	var s := _battle()
	var events := s.end_player_turn()
	_check(events[0]["type"] == "attack" and events[1]["type"] == "damage" and events[1]["who"] == "player", "standing in the zone gets hit")
	_check(s.player.hp == 7, "player lost 3 HP")
	_check(s.phase == CombatState.Phase.PLAYER and s.turn == 2, "back to the player, turn 2")
	_check(s.player.mp == 3, "MP refilled")


func _test_attack_misses_after_dodging() -> void:
	var s := _battle()
	s.move_player(Vector2i(0, 5)) # out of the plus around (2, 6)
	var events := s.end_player_turn()
	_check(events[0]["type"] == "attack" and events[1]["type"] != "damage", "dodged the announced attack")
	_check(s.player.hp == 10, "no damage after dodging")


func _test_enemy_walks_toward_player() -> void:
	var s := _battle()
	s.end_player_turn()
	_check(s.enemy.pos == Vector2i(2, 2), "enemy moved 2 tiles down: %s" % [s.enemy.pos])
	_check(not s.telegraph.has(s.enemy.pos), "enemy never targets its own tile")


func _test_win_by_killing() -> void:
	var s := _battle()
	s.enemy.pos = Vector2i(2, 4)
	s.enemy.hp = 3
	var events := s.cast(STRIKE, Vector2i(2, 4))
	_check(s.phase == CombatState.Phase.WON, "killing the enemy wins")
	_check(events.back()["type"] == "end", "last event is the end of the fight")
	_check(s.end_player_turn().is_empty(), "no more turns after the end")


func _test_mana_and_range() -> void:
	var s := _battle()
	var strike_range := s.cells_in_range(STRIKE)
	_check(strike_range.has(Vector2i(2, 3)) and not strike_range.has(Vector2i(2, 2)), "strike reaches 3 tiles, not 4")
	_check(not strike_range.has(Vector2i(2, 6)), "strike cannot target your own tile")
	_check(s.cast(STRIKE, Vector2i(2, 2)).is_empty(), "out of range is refused")
	_check(not s.cast(STRIKE, Vector2i(2, 4)).is_empty(), "first strike")
	_check(s.player.mana == 2, "strike costs 2 mana")
	_check(not s.cast(STRIKE, Vector2i(2, 4)).is_empty(), "second strike")
	_check(s.cast_blocker(STRIKE) == "No mana", "third strike blocked by mana: %s" % s.cast_blocker(STRIKE))
	s.end_player_turn()
	_check(s.player.mana == 4 and s.cast_blocker(STRIKE) == "", "mana refills next turn")


func _test_turn_and_cooldown_conditions() -> void:
	var s := _battle()
	_check(s.cast_blocker(BURST) == "Turn 3", "burst locked until turn 3: %s" % s.cast_blocker(BURST))
	s.enemy.pos = Vector2i(2, 5)
	_check(not s.cast(PUSH, Vector2i(2, 5)).is_empty(), "push cast")
	_check(s.cast_blocker(PUSH) == "Ready in 2", "push cooldown 2 right after casting: %s" % s.cast_blocker(PUSH))
	s.end_player_turn()
	_check(s.cast_blocker(PUSH) == "Ready in 1", "push still cooling down on turn 2: %s" % s.cast_blocker(PUSH))
	s.player.hp = 99
	s.end_player_turn()
	_check(s.cast_blocker(PUSH) == "", "push ready again on turn 3")
	_check(s.cast_blocker(BURST) == "", "burst available on turn 3")
	s.cast(BURST, Vector2i(0, 0) if s.cells_in_range(BURST).has(Vector2i(0, 0)) else s.cells_in_range(BURST)[0])
	_check(s.cast_blocker(BURST) == "Ready in 1", "burst once per turn: %s" % s.cast_blocker(BURST))


func _test_preview_changes_nothing() -> void:
	var s := _battle()
	s.enemy.pos = Vector2i(2, 5)
	var before := s.snapshot()
	var events := s.preview_cast(PUSH, Vector2i(2, 5))
	_check(events.size() >= 2 and events[1]["type"] == "push", "preview reports the push")
	_check(s.snapshot() == before, "preview leaves the state untouched")
	_check(s.preview_cast(STRIKE, Vector2i(0, 0)).is_empty(), "no preview out of range")


func _test_area_hits_everyone() -> void:
	var s := _battle()
	s.turn = 3
	s.enemy.pos = Vector2i(1, 5)
	var events := s.cast(BURST, Vector2i(2, 5)) # plus around (2,5) covers you and the enemy
	var hit := []
	for e in events:
		if e["type"] == "damage":
			hit.append(e["who"])
	_check(hit == ["enemy"], "burst spares you and hits the enemy: %s" % [hit])
	_check(s.player.hp == 10 and s.enemy.hp == 9, "only the enemy loses 3 HP")


func _test_push() -> void:
	var s := _battle()
	s.enemy.pos = Vector2i(2, 5)
	_check(s.cast(PUSH, Vector2i(2, 4)).is_empty(), "push needs a unit on the target")
	var events := s.cast(PUSH, Vector2i(2, 5))
	_check(s.enemy.pos == Vector2i(2, 3), "pushed 2 tiles up: %s" % [s.enemy.pos])
	_check(events[1]["type"] == "push" and not events[1]["collided"], "free push, no damage")
	var t := _battle()
	t.player.pos = Vector2i(3, 6)
	t.enemy.pos = Vector2i(3, 5)
	events = t.cast(PUSH, Vector2i(3, 5)) # rock at (3, 4)
	_check(t.enemy.pos == Vector2i(3, 5), "rock stops the push")
	_check(events[1]["collided"] and t.enemy.hp == 10, "collision deals 2 damage")


func _test_enemy_hit_by_own_attack() -> void:
	var s := _battle()
	s.enemy.pos = Vector2i(2, 5) # inside its own announced plus
	s.end_player_turn()
	_check(s.enemy.hp == 9, "enemy takes its own attack: %d" % s.enemy.hp)


func _test_lose_at_zero_hp() -> void:
	var s := _battle()
	s.player.hp = 3
	s.end_player_turn()
	_check(s.phase == CombatState.Phase.LOST, "lost at 0 HP")
	_check(s.reachable_for_player().is_empty(), "cannot move after losing")


func _test_snapshot_restore() -> void:
	var s := _battle()
	var saved := s.snapshot()
	s.move_player(Vector2i(2, 4))
	s.cast(STRIKE, Vector2i(2, 3))
	s.end_player_turn()
	_check(s.turn == 2, "state changed before restore")
	s.restore(saved)
	_check(s.turn == 1 and s.player.pos == Vector2i(2, 6) and s.player.mp == 3, "player restored")
	_check(s.enemy.pos == Vector2i(2, 0), "enemy restored")
	_check(s.telegraph.has(Vector2i(2, 6)), "announced attack restored")
	_check(s.player.mana == 4 and s.spells.size() == 3 and s.spells[PUSH].id == &"push", "mana and spells restored")
	# Same actions after a restore give the same result: nothing is random.
	var a := s.snapshot()
	s.end_player_turn()
	var after_first := s.snapshot()
	s.restore(a)
	s.end_player_turn()
	_check(s.snapshot() == after_first, "replaying a turn is deterministic")


func _test_enemy_reach() -> void:
	var s := CombatState.new_battle(GridState.new(5, 7), Vector2i(2, 6), Vector2i(2, 0))
	_check(s.telegraph.is_empty(), "enemy 6 tiles away cannot reach you: %s" % [s.telegraph])
	s.enemy.pos = Vector2i(2, 3)
	s.pattern_index = 0
	s.announce_attack()
	_check(s.telegraph.has(Vector2i(2, 6)) and not s.telegraph.has(Vector2i(1, 6)), "plus clipped to 3 tiles from the enemy: %s" % [s.telegraph])


func _test_elements_counted() -> void:
	var fire := _spell(&"f", {"element": SpellData.FIRE, "mana_cost": 1, "max_range": 3, "damage": 1})
	var water := _spell(&"w", {"element": SpellData.WATER, "mana_cost": 1, "max_range": 3, "damage": 1})
	var s := _battle([fire, water, _strike()])
	s.cast(0, Vector2i(2, 5))
	s.cast(0, Vector2i(2, 5))
	s.cast(1, Vector2i(2, 5))
	s.cast(2, Vector2i(2, 5)) # no element
	_check(s.elements_cast == {SpellData.FIRE: 2, SpellData.WATER: 1}, "elements cast are counted: %s" % [s.elements_cast])


func _test_burn_and_target_condition() -> void:
	var bolt := _spell(&"bolt", {"element": SpellData.FIRE, "mana_cost": 1, "max_range": 4, "damage": 2, "applies_status": &"burn", "status_turns": 2})
	var scald := _spell(&"scald", {"element": SpellData.WATER, "mana_cost": 1, "max_range": 4, "damage": 5, "requires_target_status": &"burn", "consumes_target_status": true})
	var s := _battle([bolt, scald, _strike()])
	s.enemy.pos = Vector2i(2, 3)
	_check(not s.can_target(1, Vector2i(2, 3)), "scald refused on an enemy that is not burning")
	s.cast(0, Vector2i(2, 3))
	_check(s.enemy.has_status(&"burn") and s.enemy.statuses[&"burn"] == 2, "bolt burns for 2 turns")
	_check(s.can_target(1, Vector2i(2, 3)), "scald allowed on a burning enemy")
	var events := s.end_player_turn()
	_check(events[0]["type"] == "damage" and events[0]["source"] == "burn" and events[0]["who"] == "enemy", "burn ticks at the start of the enemy turn")
	_check(s.enemy.statuses[&"burn"] == 1, "one burn turn left")
	s.player.hp = 99
	s.end_player_turn()
	_check(not s.enemy.has_status(&"burn"), "burn wears off")
	_check(s.enemy.hp == 12 - 2 - 1 - 1, "bolt 2 + burn 1 + 1: %d" % s.enemy.hp)
	var t := _battle([bolt, scald, _strike()])
	t.enemy.pos = Vector2i(2, 3)
	t.cast(0, Vector2i(2, 3))
	t.cast(1, Vector2i(2, 3))
	_check(t.enemy.hp == 12 - 2 - 5 and not t.enemy.has_status(&"burn"), "scald hits 5 and puts the burn out")


func _test_fire_tile() -> void:
	var flames := _spell(&"flames", {"element": SpellData.FIRE, "role": SpellData.Role.AREA, "mana_cost": 1, "max_range": 3, "area": PLUS_AREA, "damage": 0, "leaves_ground": &"fire", "ground_turns": 2})
	var s := _battle([flames])
	s.cast(0, Vector2i(2, 5)) # plus around (2,5) touches your tile (2,6)
	_check(s.ground_at(Vector2i(2, 5)) == &"fire" and s.ground_at(Vector2i(2, 4)) == &"fire", "fire left on the area")
	_check(s.ground_at(Vector2i(2, 6)) == &"", "no fire under the caster")
	var events := s.move(Vector2i(2, 4)) # the detour would take 4 MP: walks through
	_check(_damage_by(events, "player") == 0 and s.player.statuses.get(&"burn", 0) == CombatState.FIRE_BURN_TURNS, "walking through fire burns, no direct damage: %s" % [events])
	s.move(Vector2i(2, 5)) # more fire: refreshed, not stacked
	_check(s.player.statuses[&"burn"] == CombatState.FIRE_BURN_TURNS, "burn from fire does not stack")
	# Enemy standing on fire at the start of its turn.
	var t := _battle([flames])
	t.enemy.pos = Vector2i(2, 4)
	t.cast(0, Vector2i(2, 5))
	t.player.hp = 99
	events = t.end_player_turn()
	_check(events[0]["type"] == "status" and events[1]["type"] == "damage" and events[1]["source"] == "burn" and _damage_by(events, "enemy") == 1, "enemy on fire at the start of its turn: burns, 1 damage: %s" % [events.slice(0, 3)])
	# Burns out after its turns.
	_check(t.ground_turns_at(Vector2i(2, 5)) == 1, "fire 2 turns: 1 left after a round")
	t.end_player_turn()
	_check(t.ground_at(Vector2i(2, 5)) == &"", "fire gone after 2 rounds")


func _test_paths_avoid_fire() -> void:
	var s := _battle()
	s.ground[Vector2i(2, 5)] = {"kind": &"fire", "turns": 3}
	s.player.mp = 4
	var path := s.path_for_player(Vector2i(2, 4))
	_check(path.size() == 4 and not path.has(Vector2i(2, 5)), "player path goes around fire when MP allow: %s" % [path])
	s.player.mp = 2
	path = s.path_for_player(Vector2i(2, 4))
	_check(path.has(Vector2i(2, 5)), "no detour without MP, walks through: %s" % [path])


func _test_steam_both_orders() -> void:
	var fire := _spell(&"fire", {"element": SpellData.FIRE, "mana_cost": 1, "max_range": 3, "damage": 0, "leaves_ground": &"fire"})
	var water := _spell(&"water", {"element": SpellData.WATER, "mana_cost": 1, "max_range": 3, "damage": 0, "leaves_ground": &"water"})
	var s := _battle([fire, water])
	s.enemy.pos = Vector2i(2, 4)
	s.cast(0, Vector2i(2, 4))
	_check(s.ground_at(Vector2i(2, 4)) == &"fire", "fire first")
	var events := s.cast(1, Vector2i(2, 4))
	_check(s.ground_at(Vector2i(2, 4)) == &"steam", "water on fire makes steam")
	_check(_damage_by(events, "enemy") == CombatState.STEAM_BURST_DAMAGE, "steam bursts on the enemy: %s" % [events])
	var t := _battle([fire, water])
	t.cast(1, Vector2i(2, 4))
	_check(t.ground_at(Vector2i(2, 4)) == &"water", "puddle first")
	t.cast(0, Vector2i(2, 4))
	_check(t.ground_at(Vector2i(2, 4)) == &"steam", "fire on a puddle makes steam")
	t.player.hp = 99
	t.end_player_turn()
	t.end_player_turn()
	_check(t.ground_at(Vector2i(2, 4)) == &"", "steam fades after 2 rounds")


func _test_steam_blocks_sight() -> void:
	var s := _battle()
	_check(s.cells_in_range(0).has(Vector2i(2, 3)), "clear line of sight")
	s.ground[Vector2i(2, 4)] = {"kind": &"steam", "turns": 2}
	_check(not s.cells_in_range(0).has(Vector2i(2, 3)), "steam blocks the tile behind it")
	_check(s.cells_in_range(0).has(Vector2i(2, 4)), "the steam tile itself can be targeted")
	_check(s.cells_in_range(0).has(Vector2i(1, 4)), "diagonal lines past the steam stay open")


func _test_steam_hides_player() -> void:
	var s := _battle()
	s.player.hp = 99
	s.end_player_turn() # enemy sees you at (2,6)
	s.ground[Vector2i(0, 6)] = {"kind": &"steam", "turns": 2}
	s.move_player(Vector2i(0, 6))
	_check(not s.player_visible(), "hidden in steam")
	var events := s.end_player_turn()
	_check(s.last_seen == Vector2i(2, 6), "enemy remembers where it saw you")
	_check(s.telegraph.has(Vector2i(2, 6)) or s.telegraph.has(Vector2i(2, 5)), "next attack aims at the last seen tile: %s" % [s.telegraph])
	_check(_damage_by(events, "player") >= 1, "steam hurts you at the start of your turn")


func _test_passives() -> void:
	var guard := _spell(&"guard", {"max_range": 1, "passive_armor": 2, "passive_armor_needs_contact": true})
	var exposed := _spell(&"exposed", {"max_range": 4, "passive_fragility": 1})
	var s := _battle([guard, exposed])
	_check(s.damage_to_player(3) == 4, "away from the enemy: fragility only, 3 -> 4")
	s.enemy.pos = Vector2i(2, 5)
	_check(s.damage_to_player(3) == 2, "next to the enemy: armor 2 and fragility 1, 3 -> 2")
	_check(s.damage_to_player(1) == 1, "armor never brings a hit below 1")
	s.enemy.pos = Vector2i(1, 6)
	s.pattern_index = 0
	s.announce_attack() # plus on (2,6)
	s.end_player_turn()
	_check(s.player.hp == 8, "announced attack at contact deals 2: %d" % s.player.hp)


func _test_move_preview() -> void:
	var s := _battle()
	var before := s.snapshot()
	_check(s.preview_move_damage(Vector2i(2, 6)) == 3, "staying in the plus costs 3")
	_check(s.preview_move_damage(Vector2i(0, 5)) == 0, "dodging costs nothing")
	_check(s.snapshot() == before, "move preview leaves the state untouched")


func _test_spell_files() -> void:
	var dir := DirAccess.open("res://data/spells")
	var count := 0
	var elements := {}
	var roles := {}
	var melee := false
	var ranged := false
	for file in dir.get_files():
		if not file.ends_with(".tres"):
			continue
		var spell: SpellData = load("res://data/spells/" + file)
		count += 1
		elements[spell.element] = true
		roles[spell.role] = roles.get(spell.role, 0) + 1
		_check(spell.passive_name != "", "%s has a passive" % file)
		melee = melee or (spell.is_melee() and spell.passive_armor > 0)
		ranged = ranged or (not spell.is_melee() and spell.passive_fragility > 0)
	_check(count >= 6, "at least six spells: %d" % count)
	_check(elements.has(SpellData.FIRE) and elements.has(SpellData.WATER), "fire and water spells")
	_check(melee and ranged, "a melee spell with armor and a ranged one with fragility")
	for role in SpellData.Role.values():
		_check(roles.get(role, 0) >= 2, "at least 2 spells of role %d" % role)
	var tiers := {}
	for file in dir.get_files():
		if file.ends_with(".tres"):
			var tier: int = load("res://data/spells/" + file).tier
			tiers[tier] = tiers.get(tier, 0) + 1
	for tier in [1, 2, 3]:
		_check(tiers.get(tier, 0) >= 2, "rewards after fight %d offer 2 spells of that tier" % tier)
	var starter_elements := {}
	for file in DirAccess.open("res://data/starters").get_files():
		if file.ends_with(".tres"):
			var starter: SpellData = load("res://data/starters/" + file)
			_check(starter.tier == 0, "%s is a starter, never a reward" % file)
			starter_elements[starter.element] = true
	_check(starter_elements.has(SpellData.FIRE) and starter_elements.has(SpellData.WATER), "starters can fill the ultimate's pips")


func _test_jump() -> void:
	var dash := _spell(&"dash", {"element": SpellData.FIRE, "role": SpellData.Role.PLACEMENT, "mana_cost": 1, "min_range": 2, "max_range": 3, "effect": SpellData.Effect.JUMP, "leaves_ground": &"fire", "ground_turns": 2})
	var s := _battle([dash])
	s.enemy.pos = Vector2i(2, 4)
	_check(not s.can_target(0, Vector2i(2, 4)), "cannot jump onto the enemy")
	var events := s.cast(0, Vector2i(0, 5))
	_check(s.player.pos == Vector2i(0, 5) and events[1]["type"] == "move", "jumped to (0,5)")
	_check(s.ground_at(Vector2i(2, 6)) == &"fire" and s.ground_at(Vector2i(0, 5)) == &"", "fire left behind, not under you")


func _enemy(kind: EnemyData.Kind, fields: Dictionary = {}) -> EnemyData:
	var data := EnemyData.new()
	data.kind = kind
	data.max_hp = 20
	data.damage = 3
	data.steps = 2
	data.reach = 99
	for key: String in fields:
		data.set(key, fields[key])
	return data


func _kind_battle(kind: EnemyData.Kind, player_at: Vector2i, enemy_at: Vector2i, fields: Dictionary = {}) -> CombatState:
	var no_rocks: Array[Vector2i] = []
	var spells: Array[SpellData] = [_strike(), _burst(), _pusher()]
	return CombatState.new_battle(GridState.new(5, 7, no_rocks), player_at, enemy_at, spells, _enemy(kind, fields))


func _test_archer() -> void:
	var s := _kind_battle(EnemyData.Kind.ARCHER, Vector2i(2, 6), Vector2i(2, 0))
	_check(s.telegraph.has(Vector2i(2, 6)) and s.telegraph.has(Vector2i(2, 1)) and s.telegraph.size() == 6, "lined up: shoots the whole column: %s" % [s.telegraph])
	s.move_player(Vector2i(0, 5))
	var events := s.end_player_turn()
	_check(_damage_by(events, "player") == 0, "stepping out of the line dodges")
	_check(s.enemy.pos.x == 0 or s.enemy.pos.y == 5, "archer lines up again: %s" % [s.enemy.pos])
	_check(s.telegraph.has(Vector2i(0, 5)), "and aims at the player")
	# A rock in the line stops the arrow.
	var rocks: Array[Vector2i] = [Vector2i(2, 3)]
	var r := CombatState.new_battle(GridState.new(5, 7, rocks), Vector2i(2, 6), Vector2i(2, 0), [_strike()] as Array[SpellData], _enemy(EnemyData.Kind.ARCHER))
	_check(r.telegraph == ([Vector2i(2, 1), Vector2i(2, 2)] as Array[Vector2i]), "rock stops the shot: %s" % [r.telegraph])


func _test_charger_hits_and_slams() -> void:
	var s := _kind_battle(EnemyData.Kind.CHARGER, Vector2i(2, 4), Vector2i(2, 0), {"damage": 4, "steps": 1})
	_check(s.telegraph.size() == CombatState.CHARGE_LENGTH and s.telegraph[0] == Vector2i(2, 1), "charge line of 5 toward the player: %s" % [s.telegraph])
	var events := s.end_player_turn()
	_check(_damage_by(events, "player") == 4, "standing in the charge gets hit")
	_check(s.enemy.pos.y >= 2 and s.enemy.pos.y <= 3, "charger stopped right before the player: %s" % [s.enemy.pos])
	# Dodge: it runs to the wall and hurts itself.
	var d := _kind_battle(EnemyData.Kind.CHARGER, Vector2i(2, 4), Vector2i(2, 2), {"damage": 4, "steps": 1})
	_check(d.telegraph == ([Vector2i(2, 3), Vector2i(2, 4), Vector2i(2, 5), Vector2i(2, 6)] as Array[Vector2i]), "line stops at the wall: %s" % [d.telegraph])
	d.move_player(Vector2i(3, 4))
	events = d.end_player_turn()
	_check(_damage_by(events, "player") == 0, "dodged the charge")
	_check(_damage_by(events, "enemy") == CombatState.SLAM_DAMAGE, "slammed into the wall")


func _test_charger_pushed_keeps_facing() -> void:
	var s := _kind_battle(EnemyData.Kind.CHARGER, Vector2i(2, 4), Vector2i(2, 3))
	var events := s.cast(PUSH, Vector2i(2, 3))
	_check(s.enemy.pos == Vector2i(2, 1), "pushed 2 up")
	_check(s.telegraph[0] == Vector2i(2, 2) and s.aim_dir == Vector2i.DOWN, "its charge moved with it: %s" % [s.telegraph])
	_check(events.any(func(e): return e["type"] == "announce"), "the view is told")


func _test_bomber_two_turn_delay() -> void:
	var s := _kind_battle(EnemyData.Kind.BOMBER, Vector2i(2, 4), Vector2i(2, 0), {"steps": 1, "reach": 5})
	_check(s.telegraph.is_empty() and s.telegraph_later.has(Vector2i(2, 4)), "first bomb in the air, nothing lands this turn")
	var events := s.end_player_turn()
	_check(_damage_by(events, "player") == 0, "nothing landed on turn 1")
	_check(s.telegraph.has(Vector2i(2, 4)) and s.telegraph_later.has(Vector2i(2, 4)), "bomb 1 lands next turn, bomb 2 in the air")
	events = s.end_player_turn()
	_check(_damage_by(events, "player") == 3, "bomb 1 landed")


func _test_enemy_files() -> void:
	var dir := DirAccess.open("res://data/enemies")
	var kinds := {}
	for file in dir.get_files():
		if file.ends_with(".tres"):
			var data: EnemyData = load("res://data/enemies/" + file)
			kinds[data.kind] = true
			_check(data.display_name != "" and data.description != "", "%s has a name and a line" % file)
	_check(kinds.size() == EnemyData.Kind.size(), "one file per enemy kind")


func _test_ultimate_pips() -> void:
	var fire := _spell(&"fire", {"element": SpellData.FIRE, "mana_cost": 1, "damage": 1, "max_range": 6})
	var water := _spell(&"water", {"element": SpellData.WATER, "mana_cost": 1, "damage": 1, "max_range": 6})
	var ult: SpellData = load("res://data/ultimates/geyser.tres")
	var no_rocks: Array[Vector2i] = []
	var s := CombatState.new_battle(GridState.new(5, 7, no_rocks), Vector2i(2, 6), Vector2i(2, 2), [fire, water] as Array[SpellData], null, ult)
	_check(s.pips().size() == 2 and not s.ultimate_ready(), "two empty pips")
	_check(s.cast_blocker(CombatState.ULTIMATE) != "", "ultimate locked")
	s.cast(0, Vector2i(2, 2))
	s.cast(0, Vector2i(2, 2))
	_check(s.pips()[0]["filled"] and not s.pips()[1]["filled"], "two fire spells fill only the fire pip")
	s.cast(1, Vector2i(2, 2))
	_check(s.ultimate_ready() and s.cast_blocker(CombatState.ULTIMATE) == "", "fire + water: unlocked")
	var hp := s.enemy.hp
	var events := s.cast(CombatState.ULTIMATE, Vector2i(2, 3))
	_check(not events.is_empty() and s.enemy.hp == hp - ult.damage, "geyser hits")
	_check(s.ground_at(Vector2i(2, 2)) == CombatState.STEAM, "and leaves steam")
	_check(not s.ultimate_ready() and s.charge.is_empty(), "pips empty after the ultimate")
