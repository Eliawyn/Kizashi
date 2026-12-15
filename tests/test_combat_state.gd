extends SceneTree
## Run: Godot --headless --path . --script res://tests/test_combat_state.gd

var _failures := 0


func _initialize() -> void:
	_test_start_has_announced_attack()
	_test_movement_points()
	_test_attack_hits_when_standing_still()
	_test_attack_misses_after_dodging()
	_test_enemy_walks_toward_player()
	_test_win_by_surviving()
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
	return CombatState.new_battle(GridState.new(5, 7, obstacles), Vector2i(2, 6), Vector2i(2, 0))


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
	_check(events[0]["type"] == "attack" and events[0]["hit_player"], "standing in the zone gets hit")
	_check(s.player.hp == 7, "player lost 3 HP")
	_check(s.phase == CombatState.Phase.PLAYER and s.turn == 2, "back to the player, turn 2")
	_check(s.player.mp == 3, "MP refilled")


func _test_attack_misses_after_dodging() -> void:
	var s := _battle()
	s.move_player(Vector2i(0, 5)) # out of the plus around (2, 6)
	var events := s.end_player_turn()
	_check(not events[0]["hit_player"], "dodged the announced attack")
	_check(s.player.hp == 10, "no damage after dodging")


func _test_enemy_walks_toward_player() -> void:
	var s := _battle()
	s.end_player_turn()
	_check(s.enemy.pos == Vector2i(2, 2), "enemy moved 2 tiles down: %s" % [s.enemy.pos])
	_check(not s.telegraph.has(s.enemy.pos), "enemy never targets its own tile")


func _test_win_by_surviving() -> void:
	var s := _battle()
	s.turns_to_survive = 2
	s.player.max_hp = 99
	s.player.hp = 99
	s.end_player_turn()
	var events := s.end_player_turn()
	_check(s.phase == CombatState.Phase.WON, "won after surviving 2 turns")
	_check(events.back()["type"] == "end", "last event is the end of the fight")
	_check(s.end_player_turn().is_empty(), "no more turns after the end")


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
	s.end_player_turn()
	_check(s.turn == 2, "state changed before restore")
	s.restore(saved)
	_check(s.turn == 1 and s.player.pos == Vector2i(2, 6) and s.player.mp == 3, "player restored")
	_check(s.enemy.pos == Vector2i(2, 0), "enemy restored")
	_check(s.telegraph.has(Vector2i(2, 6)), "announced attack restored")
	# Same actions after a restore give the same result: nothing is random.
	var a := s.snapshot()
	s.end_player_turn()
	var after_first := s.snapshot()
	s.restore(a)
	s.end_player_turn()
	_check(s.snapshot() == after_first, "replaying a turn is deterministic")
