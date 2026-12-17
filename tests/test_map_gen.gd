extends SceneTree
## Run: Godot --headless --path . --script res://tests/test_map_gen.gd
## Generates many maps and checks: every free cell is reachable from the
## player, both starts are free, density stays in bounds, same seed gives
## the same map.

const COLS := 7
const ROWS := 9
const PLAYER := Vector2i(3, 8)
const ENEMY := Vector2i(3, 0)


func _initialize() -> void:
	var failures := 0
	for seed_value in 300:
		var rocks := MapGen.generate(COLS, ROWS, PLAYER, ENEMY, seed_value)
		var grid := GridState.new(COLS, ROWS, rocks)
		var reach := grid.reachable(PLAYER, COLS * ROWS)
		if rocks.is_empty():
			failures += 1
			print("seed %d: no map" % seed_value)
			continue
		if grid.is_obstacle(PLAYER) or grid.is_obstacle(ENEMY) or not reach.has(ENEMY):
			failures += 1
			print("seed %d: start blocked or enemy cut off" % seed_value)
		var free := COLS * ROWS - rocks.size()
		if reach.size() != free:
			failures += 1
			print("seed %d: %d free cells, %d reachable" % [seed_value, free, reach.size()])
		var share := float(rocks.size()) / (COLS * ROWS)
		if share < MapGen.MIN_DENSITY or share > MapGen.MAX_DENSITY:
			failures += 1
			print("seed %d: density %.2f" % [seed_value, share])
	var a := MapGen.generate(COLS, ROWS, PLAYER, ENEMY, 42)
	var b := MapGen.generate(COLS, ROWS, PLAYER, ENEMY, 42)
	a.sort()
	b.sort()
	if a != b:
		failures += 1
		print("same seed gave different maps")
	print("test_map_gen: %s" % ("all passed" if failures == 0 else "%d failures" % failures))
	quit(1 if failures > 0 else 0)
