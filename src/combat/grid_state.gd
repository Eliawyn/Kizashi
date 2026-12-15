class_name GridState
extends RefCounted
## Pure terrain data for the combat grid: size and obstacles.
## No nodes, no drawing. Units live in CombatState and are passed in as
## `blocked` cells when they get in the way.

const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var columns: int
var rows: int
var obstacles: Dictionary = {} # Vector2i -> true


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


## Every cell reachable from `from` in at most `max_steps` steps, mapped to
## its distance (`from` itself is included at 0).
func reachable(from: Vector2i, max_steps: int, blocked: Dictionary = {}) -> Dictionary:
	var distance := {from: 0}
	var frontier: Array[Vector2i] = [from]
	while not frontier.is_empty():
		var current: Vector2i = frontier.pop_front()
		if distance[current] >= max_steps:
			continue
		for dir in DIRECTIONS:
			var next := current + dir
			if is_walkable(next) and not blocked.has(next) and not distance.has(next):
				distance[next] = distance[current] + 1
				frontier.append(next)
	return distance


## Shortest 4-direction path from `from` to `to`, one tile per step.
## Returns the steps after `from` (ending on `to`), or an empty array when
## `to` is unreachable or equal to `from`. Deterministic: same input, same path.
func find_path(from: Vector2i, to: Vector2i, blocked: Dictionary = {}) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if from == to or not is_walkable(to) or blocked.has(to):
		return path
	var came_from := {from: from}
	var frontier: Array[Vector2i] = [from]
	while not frontier.is_empty():
		var current: Vector2i = frontier.pop_front()
		if current == to:
			break
		for dir in DIRECTIONS:
			var next := current + dir
			if is_walkable(next) and not blocked.has(next) and not came_from.has(next):
				came_from[next] = current
				frontier.append(next)
	if not came_from.has(to):
		return path
	var step := to
	while step != from:
		path.push_front(step)
		step = came_from[step]
	return path


func to_dict() -> Dictionary:
	return {"columns": columns, "rows": rows, "obstacles": obstacles.keys()}


static func from_dict(data: Dictionary) -> GridState:
	var cells: Array[Vector2i] = []
	cells.assign(data["obstacles"])
	return GridState.new(data["columns"], data["rows"], cells)
