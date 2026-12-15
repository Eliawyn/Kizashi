extends SceneTree
## Run: Godot --headless --path . --script res://tests/test_grid_state.gd

const GridStateScript := preload("res://src/combat/grid_state.gd")

var _failures := 0


func _initialize() -> void:
	_test_bounds()
	_test_straight_path()
	_test_path_around_obstacle()
	_test_unreachable()
	_test_reachable_and_blocked()
	if _failures == 0:
		print("test_grid_state: all passed")
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)


func _test_bounds() -> void:
	var g = GridStateScript.new(5, 7)
	_check(g.is_inside(Vector2i(0, 0)), "corner (0,0) inside")
	_check(g.is_inside(Vector2i(4, 6)), "corner (4,6) inside")
	_check(not g.is_inside(Vector2i(5, 0)), "x=5 outside")
	_check(not g.is_inside(Vector2i(0, -1)), "y=-1 outside")


func _test_straight_path() -> void:
	var g = GridStateScript.new(5, 7)
	var path: Array[Vector2i] = g.find_path(Vector2i(2, 6), Vector2i(2, 3))
	_check(path == [Vector2i(2, 5), Vector2i(2, 4), Vector2i(2, 3)], "straight path up: %s" % [path])
	_check(g.find_path(Vector2i(1, 1), Vector2i(1, 1)).is_empty(), "same cell gives no path")


func _test_path_around_obstacle() -> void:
	var g = GridStateScript.new(5, 7, [Vector2i(2, 5)] as Array[Vector2i])
	var path: Array[Vector2i] = g.find_path(Vector2i(2, 6), Vector2i(2, 4))
	_check(path.size() == 4, "detour takes 4 steps: %s" % [path])
	_check(not path.has(Vector2i(2, 5)), "path avoids the obstacle")
	_check(path.back() == Vector2i(2, 4), "path ends on target")
	_check(g.find_path(Vector2i(2, 6), Vector2i(2, 5)).is_empty(), "cannot walk onto an obstacle")


func _test_unreachable() -> void:
	# Wall off the top-left corner.
	var g = GridStateScript.new(5, 7, [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)] as Array[Vector2i])
	_check(g.find_path(Vector2i(4, 6), Vector2i(0, 0)).is_empty(), "walled-off cell is unreachable")
	_check(g.find_path(Vector2i(0, 0), Vector2i(9, 9)).is_empty(), "outside cell is unreachable")


func _test_reachable_and_blocked() -> void:
	var g = GridStateScript.new(5, 7)
	var reach: Dictionary = g.reachable(Vector2i(2, 6), 2)
	_check(reach[Vector2i(2, 6)] == 0, "start is at distance 0")
	_check(reach.has(Vector2i(2, 4)) and not reach.has(Vector2i(2, 3)), "2 steps max")
	var blocked := {Vector2i(2, 5): true}
	_check(g.find_path(Vector2i(2, 6), Vector2i(2, 4), blocked).size() == 4, "blocked cell forces a detour")
	_check(g.find_path(Vector2i(2, 6), Vector2i(2, 5), blocked).is_empty(), "cannot end on a blocked cell")
