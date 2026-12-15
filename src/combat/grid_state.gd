class_name GridState
extends RefCounted
## Pure data for the combat grid: size, obstacles and unit positions.
## No nodes, no drawing: the view reads this, it never stores game rules.

const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var columns: int
var rows: int
var obstacles: Dictionary = {} # Vector2i -> true
var player_pos := Vector2i.ZERO


func _init(p_columns: int = 5, p_rows: int = 7, p_obstacles: Array[Vector2i] = []) -> void:
	columns = p_columns
	rows = p_rows
	for cell in p_obstacles:
		obstacles[cell] = true


func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < columns and cell.y < rows


func is_obstacle(cell: Vector2i) -> bool:
	return obstacles.has(cell)


func is_walkable(cell: Vector2i) -> bool:
	return is_inside(cell) and not is_obstacle(cell)


## Shortest 4-direction path from `from` to `to`, one tile per step.
## Returns the steps after `from` (ending on `to`), or an empty array when
## `to` is unreachable or equal to `from`. Deterministic: same input, same path.
func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if from == to or not is_walkable(to):
		return path
	var came_from := {from: from}
	var frontier: Array[Vector2i] = [from]
	while not frontier.is_empty():
		var current: Vector2i = frontier.pop_front()
		if current == to:
			break
		for dir in DIRECTIONS:
			var next := current + dir
			if is_walkable(next) and not came_from.has(next):
				came_from[next] = current
				frontier.append(next)
	if not came_from.has(to):
		return path
	var step := to
	while step != from:
		path.push_front(step)
		step = came_from[step]
	return path
