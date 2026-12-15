class_name Board
extends Control
## Draws a GridState as tiles and turns taps into cell coordinates.
## Tile size = min(width / columns, height / rows), grid centred in this
## control, recomputed whenever the control is resized.
##
## Taps arrive as mouse clicks: on iPhone, Godot's "emulate mouse from touch"
## (on by default) turns a touch into a left click, so one code path serves
## both the Mac and the phone.

signal cell_tapped(cell: Vector2i)
signal layout_changed

const TILE_SCENE := preload("res://src/battle/tile.tscn")
const NO_CELL := Vector2i(-1, -1)

var state: GridState
var tile_size := 0.0
var origin := Vector2.ZERO
var selected_cell := NO_CELL

var _tiles := {} # Vector2i -> Tile


func setup(p_state: GridState) -> void:
	state = p_state
	for tile in _tiles.values():
		tile.queue_free()
	_tiles.clear()
	selected_cell = NO_CELL
	for y in state.rows:
		for x in state.columns:
			var tile: Tile = TILE_SCENE.instantiate()
			tile.cell = Vector2i(x, y)
			tile.look = Tile.Look.OBSTACLE if state.is_obstacle(tile.cell) else Tile.Look.FLOOR
			add_child(tile)
			move_child(tile, _tiles.size()) # tiles stay under units
			_tiles[tile.cell] = tile
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _layout() -> void:
	if state == null:
		return
	tile_size = floorf(minf(size.x / state.columns, size.y / state.rows))
	var grid_size := Vector2(state.columns, state.rows) * tile_size
	origin = ((size - grid_size) / 2.0).floor()
	for cell: Vector2i in _tiles:
		var tile: Tile = _tiles[cell]
		tile.position = origin + Vector2(cell) * tile_size
		tile.size = Vector2(tile_size, tile_size)
	layout_changed.emit()


func cell_center(cell: Vector2i) -> Vector2:
	return origin + (Vector2(cell) + Vector2(0.5, 0.5)) * tile_size


func cell_at(local_pos: Vector2) -> Vector2i:
	if tile_size <= 0.0:
		return NO_CELL
	var cell := Vector2i(((local_pos - origin) / tile_size).floor())
	return cell if state.is_inside(cell) else NO_CELL


func select(cell: Vector2i) -> void:
	if _tiles.has(selected_cell):
		_tiles[selected_cell].selected = false
	selected_cell = cell
	if _tiles.has(cell):
		_tiles[cell].selected = true


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var cell := cell_at(click.position)
	if cell == NO_CELL:
		return
	accept_event()
	select(cell)
	cell_tapped.emit(cell)
