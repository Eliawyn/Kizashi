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
	if _failures == 0:
		print("test_combat_state: all passed")
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)


func _battle() -> CombatState:
	var obstacles: Array[Vector2i] = [Vector2i(1, 2), Vector2i(3, 4)]
	var spells: Array[SpellData] = [load("res://data/spells/strike.tres"), load("res://data/spells/burst.tres"), load("res://data/spells/push.tres")]
	return CombatState.new_battle(GridState.new(5, 7, obstacles), Vector2i(2, 6), Vector2i(2, 0), spells)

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
