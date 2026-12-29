extends RefCounted
## Visée pure : axe, libre, ligne de vue, croix et carré. Aucune mutation.

const CombatState := preload("res://scripts/core/combat_state.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")


static func manhattan(a: Vector2i, b: Vector2i) -> int:
	return IsoGrid.manhattan(a, b)


static func is_axis(a: Vector2i, b: Vector2i) -> bool:
	return a != b and (a.x == b.x or a.y == b.y)


static func in_band(a: Vector2i, b: Vector2i, minimum: int, maximum: int, axis_only: bool) -> bool:
	var dist: int = manhattan(a, b)
	if dist < minimum or dist > maximum:
		return false
	return not axis_only or is_axis(a, b)


static func cross(center: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [center]
	for dir: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		var cell: Vector2i = center + dir
		if IsoGrid.in_grid(cell):
			cells.append(cell)
	return cells


static func square(center: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var cell: Vector2i = center + Vector2i(dx, dy)
			if IsoGrid.in_grid(cell):
				cells.append(cell)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a == center:
			return true
		if b == center:
			return false
		var da: int = manhattan(center, a)
		var db: int = manhattan(center, b)
		if da != db:
			return da < db
		return IsoGrid.reading_index(a) < IsoGrid.reading_index(b))
	return cells


## Cases strictement traversées par le segment des centres, coins compris.
static func traversed(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if a == b:
		return cells
	var x0: int = a.x
	var y0: int = a.y
	var x1: int = b.x
	var y1: int = b.y
	var dx: int = absi(x1 - x0)
	var dy: int = absi(y1 - y0)
	var sx: int = 1 if x0 < x1 else -1
	var sy: int = 1 if y0 < y1 else -1
	var err: int = dx - dy
	var x: int = x0
	var y: int = y0
	while x != x1 or y != y1:
		var e2: int = err * 2
		var step_x: bool = e2 > -dy
		var step_y: bool = e2 < dx
		if step_x and step_y:
			var side_a: Vector2i = Vector2i(x + sx, y)
			var side_b: Vector2i = Vector2i(x, y + sy)
			if IsoGrid.in_grid(side_a) and side_a != b and not side_a in cells:
				cells.append(side_a)
			if IsoGrid.in_grid(side_b) and side_b != b and not side_b in cells:
				cells.append(side_b)
			x += sx
			y += sy
			err += dx - dy
		elif step_x:
			x += sx
			err -= dy
		else:
			y += sy
			err += dx
		var cell: Vector2i = Vector2i(x, y)
		if cell != b and IsoGrid.in_grid(cell) and not cell in cells:
			cells.append(cell)
	return cells


static func opaque(s: CombatState, cell: Vector2i) -> bool:
	if s.obstacles.has(cell) and bool(s.obstacles[cell]["blocks_sight"]):
		return true
	if s.unit_at(cell) != null:
		return true
	return s.terrain.get(cell) == CombatState.STEAM


static func has_los(s: CombatState, a: Vector2i, b: Vector2i) -> bool:
	if a == b:
		return true
	var x0: int = a.x
	var y0: int = a.y
	var x1: int = b.x
	var y1: int = b.y
	var dx: int = absi(x1 - x0)
	var dy: int = absi(y1 - y0)
	var sx: int = 1 if x0 < x1 else -1
	var sy: int = 1 if y0 < y1 else -1
	var err: int = dx - dy
	var x: int = x0
	var y: int = y0
	while x != x1 or y != y1:
		var e2: int = err * 2
		var step_x: bool = e2 > -dy
		var step_y: bool = e2 < dx
		if step_x and step_y:
			var side_a: Vector2i = Vector2i(x + sx, y)
			var side_b: Vector2i = Vector2i(x, y + sy)
			if opaque(s, side_a) and opaque(s, side_b):
				return false
			x += sx
			y += sy
			err += dx - dy
		elif step_x:
			x += sx
			err -= dy
			var mid: Vector2i = Vector2i(x, y)
			if mid != b and opaque(s, mid):
				return false
		else:
			y += sy
			err += dx
			var mid: Vector2i = Vector2i(x, y)
			if mid != b and opaque(s, mid):
				return false
	return true


static func range_cells(origin: Vector2i, minimum: int, maximum: int, axis_only: bool) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for i: int in range(IsoGrid.COLS * IsoGrid.ROWS):
		var cell: Vector2i = Vector2i(i % IsoGrid.COLS, i / IsoGrid.COLS)
		if in_band(origin, cell, minimum, maximum, axis_only):
			cells.append(cell)
	return cells
