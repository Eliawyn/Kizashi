class_name MapGen
extends RefCounted
## Builds the rocks of a fight's grid from a coherent noise map, the way
## terrain generators make mountain ranges: rocks gather in clumps and
## ridges instead of being scattered one by one.
##
## 1. Sample smooth noise (FastNoiseLite, simplex) on every cell.
## 2. The highest `density` share of cells become rocks, except around
##    the two starting cells (kept clear so nobody starts boxed in).
## 3. Flood fill from the player: any free cell that can't be reached
##    becomes a rock, so there are no sealed-off pockets.
## 4. Reject and try the next seed if the enemy is cut off, or if the
##    fill swallowed too much of the grid.
## Same seed, same map: a retried fight keeps its map.

const MIN_DENSITY := 0.1
const MAX_DENSITY := 0.3
const TRIES := 40


static func generate(columns: int, rows: int, player_start: Vector2i, enemy_start: Vector2i, seed_value: int, density := 0.18) -> Array[Vector2i]:
	for attempt in TRIES:
		var rocks := _attempt(columns, rows, player_start, enemy_start, seed_value + attempt * 7919, density)
		if not rocks.is_empty() or density <= 0.0:
			return rocks
	return []


static func _attempt(columns: int, rows: int, player_start: Vector2i, enemy_start: Vector2i, seed_value: int, density: float) -> Array[Vector2i]:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.22
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 2
	var candidates: Array = []
	for y in rows:
		for x in columns:
			var cell := Vector2i(x, y)
			if _near(cell, player_start) or _near(cell, enemy_start):
				continue
			candidates.append([noise.get_noise_2d(x, y), cell])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var wanted := int(round(columns * rows * density))
	var rocks := {}
	for i in mini(wanted, candidates.size()):
		rocks[candidates[i][1]] = true
	# Fill every pocket the player can't walk to.
	var grid := GridState.new(columns, rows, Array(rocks.keys(), TYPE_VECTOR2I, "", null))
	var reach := grid.reachable(player_start, columns * rows)
	if not reach.has(enemy_start):
		return []
	for y in rows:
		for x in columns:
			var cell := Vector2i(x, y)
			if not rocks.has(cell) and not reach.has(cell):
				rocks[cell] = true
	var share := float(rocks.size()) / (columns * rows)
	if share < MIN_DENSITY or share > MAX_DENSITY:
		return []
	var result: Array[Vector2i] = []
	result.assign(rocks.keys())
	return result


## Within one step (diagonals too) of a starting cell.
static func _near(cell: Vector2i, start: Vector2i) -> bool:
	return absi(cell.x - start.x) <= 1 and absi(cell.y - start.y) <= 1
