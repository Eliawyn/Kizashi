class_name Board
extends Control
## Draws a GridState as dark stone slabs seen from above, shows overlays
## (reach, path, danger) and turns presses into drag gestures over cells.
## Tile size = min(width / columns, height / rows), grid centred in this
## control, recomputed whenever the control is resized. Each slab gets a
## thin front lip so the board reads as stone without any perspective.
##
## Input arrives as mouse events: on iPhone, Godot's "emulate mouse from
## touch" (on by default) turns a finger into the left button, so one code
## path serves both the Mac and the phone. A press keeps receiving motion and
## release events even when the finger leaves the board.

signal drag_started(cell: Vector2i, local_pos: Vector2)
signal drag_moved(cell: Vector2i, local_pos: Vector2)
signal drag_ended(cell: Vector2i, local_pos: Vector2)
signal layout_changed

const TILE_SCENE := preload("res://src/battle/tile.tscn")
const NO_CELL := Vector2i(-1, -1)

var grid: GridState
var tile_size := 0.0
## Same as tile_size (kept for the characters' sizing).
var front_unit := 0.0
## Local y of the board's top edge.
var back_y := 0.0
var origin := Vector2.ZERO

## The dotted omen lines from the enemy to its target tiles.
var intent: Intent

var _tiles := {} # Vector2i -> Tile
var _dragging := false
var _drag_cell := NO_CELL


func setup(p_grid: GridState) -> void:
	grid = p_grid
	for tile in _tiles.values():
		tile.free()
	_tiles.clear()
	for y in grid.rows:
		for x in grid.columns:
			var tile: Tile = TILE_SCENE.instantiate()
			tile.cell = Vector2i(x, y)
			tile.look = Tile.Look.OBSTACLE if grid.is_obstacle(tile.cell) else Tile.Look.FLOOR
			tile.lantern = tile.look == Tile.Look.OBSTACLE and _is_lone_rock(tile.cell)
			add_child(tile)
			move_child(tile, _tiles.size()) # tiles stay under units
			_tiles[tile.cell] = tile
	if intent == null:
		intent = Intent.new()
		intent.board = self
		add_child(intent)
	_layout()


## A rock with no rock around it (diagonals too): drawn as a stone
## lantern instead.
func _is_lone_rock(cell: Vector2i) -> bool:
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			if (dx != 0 or dy != 0) and grid.is_obstacle(cell + Vector2i(dx, dy)):
				return false
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _layout() -> void:
	if grid == null or size.x <= 0.0:
		return
	# Room under the last row for the slabs' lip.
	tile_size = floorf(minf(size.x / grid.columns, size.y / (grid.rows + 0.1)))
	front_unit = tile_size
	var grid_size := Vector2(grid.columns, grid.rows) * tile_size
	origin = ((size - grid_size) / 2.0).floor()
	back_y = origin.y
	for cell: Vector2i in _tiles:
		var tile: Tile = _tiles[cell]
		var center := cell_center(cell)
		var half := tile_size * 0.46
		var points := PackedVector2Array([center + Vector2(-half, -half), center + Vector2(half, -half), center + Vector2(half, half), center + Vector2(-half, half)])
		var thickness := tile_size * 0.07
		var box := Rect2(points[0], Vector2(half, half) * 2.0).grow(tile_size * 0.6)
		tile.position = box.position
		tile.size = box.size
		var local := PackedVector2Array()
		for point in points:
			local.append(point - box.position)
		tile.unit = tile_size
		tile.thickness = thickness
		tile.depth = 1.0
		tile.quad = local
	layout_changed.emit()


## Characters keep one size: the board is flat.
func depth_scale(_y: float) -> float:
	return 1.0


func cell_center(cell: Vector2i) -> Vector2:
	return origin + (Vector2(cell) + Vector2(0.5, 0.5)) * tile_size


## Cell under a point given in canvas coordinates (e.g. a drag that started
## on a spell slot outside the board).
func cell_at_global(global_pos: Vector2) -> Vector2i:
	return cell_at(get_global_transform().affine_inverse() * global_pos)


func cell_at(local_pos: Vector2) -> Vector2i:
	if tile_size <= 0.0:
		return NO_CELL
	var cell := Vector2i(((local_pos - origin) / tile_size).floor())
	return cell if grid.is_inside(cell) else NO_CELL


# --- Light and depth ------------------------------------------------------

## Keeps the characters drawn back to front, and lights the slabs
## around the player's lantern.
func _process(_delta: float) -> void:
	var pawns: Array[Node] = []
	var lamp := Vector2.INF
	for child in get_children():
		if child is Pawn:
			pawns.append(child)
			if child.kind == &"player" and not child.ghost:
				lamp = child.position
	pawns.sort_custom(func(a: Node, b: Node) -> bool: return a.position.y < b.position.y)
	var first := _tiles.size()
	for i in pawns.size():
		if pawns[i].get_index() != first + i:
			move_child(pawns[i], first + i)
	if intent != null and intent.get_index() != get_child_count() - 1:
		move_child(intent, -1)
	if lamp == Vector2.INF:
		return
	for cell: Vector2i in _tiles:
		var tile: Tile = _tiles[cell]
		var d := cell_center(cell).distance_to(lamp) / maxf(1.0, tile_size)
		var light := clampf(1.0 - d / 2.4, 0.0, 1.0)
		light = light * light
		if absf(tile.light - light) > 0.02:
			tile.light = light


# --- Overlays -------------------------------------------------------------

func show_reachable(cells: Array) -> void:
	_set_flag("reachable", cells)


func show_path(cells: Array) -> void:
	_set_flag("on_path", cells)


func show_target(cell: Vector2i) -> void:
	_set_flag("selected", [cell] if cell != NO_CELL else [])


func show_range(cells: Array) -> void:
	_set_flag("in_range", cells)


func show_area(cells: Array) -> void:
	_set_flag("in_area", cells)


func show_danger(cells: Array) -> void:
	_set_flag("danger", cells)
	if intent != null:
		intent.cells = cells.duplicate()


func show_danger_later(cells: Array) -> void:
	_set_flag("danger_later", cells)
	if intent != null:
		intent.later = cells.duplicate()


## Syncs every tile's ground with `ground` (cell -> {kind, turns}).
func show_ground(ground: Dictionary) -> void:
	for cell: Vector2i in _tiles:
		var tile: Tile = _tiles[cell]
		var kind: StringName = ground[cell]["kind"] if ground.has(cell) else &""
		var turns: int = ground[cell]["turns"] if ground.has(cell) else 0
		if tile.ground != kind:
			tile.ground = kind
		if tile.ground_turns != turns:
			tile.ground_turns = turns


func set_ground(cell: Vector2i, kind: StringName, turns: int) -> void:
	if _tiles.has(cell):
		_tiles[cell].ground = kind
		_tiles[cell].ground_turns = turns


func clear_preview() -> void:
	show_reachable([])
	show_path([])
	show_range([])
	show_area([])
	show_target(NO_CELL)


func flash(cells: Array) -> void:
	for cell in cells:
		if _tiles.has(cell):
			_tiles[cell].flash()


func _set_flag(flag: StringName, cells: Array) -> void:
	var wanted := {}
	for cell in cells:
		wanted[cell] = true
	for cell: Vector2i in _tiles:
		var tile: Tile = _tiles[cell]
		var value := wanted.has(cell)
		if tile.get(flag) != value:
			tile.set(flag, value)


# --- Input ----------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var cell := cell_at(button.position)
		if button.pressed:
			_dragging = true
			_drag_cell = cell
			drag_started.emit(cell, button.position)
		elif _dragging:
			_dragging = false
			drag_ended.emit(cell, button.position)
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		accept_event()
		_drag_cell = cell_at(motion.position)
		drag_moved.emit(_drag_cell, motion.position)
