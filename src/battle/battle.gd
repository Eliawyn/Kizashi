extends Control
## Battle screen: owns the GridState, lays out the board inside the phone's
## safe area (notch, home bar), keeps room at the bottom for the spell slots,
## and moves the player where the board is tapped.

@export var columns := 5
@export var rows := 7
@export var obstacles: Array[Vector2i] = [Vector2i(1, 2), Vector2i(3, 4)]
@export var player_start := Vector2i(2, 6)
## Share of the safe height reserved under the grid for the spell slot bar.
@export_range(0.0, 0.4) var bottom_bar_ratio := 0.18

var state: GridState
var player: Pawn

@onready var board: Board = %Board
@onready var bottom_bar: Control = %BottomBar


func _ready() -> void:
	state = GridState.new(columns, rows, obstacles)
	state.player_pos = player_start
	board.setup(state)
	player = Pawn.new()
	board.add_child(player)
	board.layout_changed.connect(_snap_player)
	board.cell_tapped.connect(_on_cell_tapped)
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_layout()


func _layout() -> void:
	var safe := _safe_rect()
	var pad := roundf(safe.size.x * 0.04)
	var bar_height := roundf(safe.size.y * bottom_bar_ratio)
	board.position = safe.position + Vector2(pad, pad)
	board.size = Vector2(safe.size.x - pad * 2.0, safe.size.y - bar_height - pad * 2.0)
	bottom_bar.position = Vector2(safe.position.x + pad, safe.end.y - bar_height)
	bottom_bar.size = Vector2(safe.size.x - pad * 2.0, bar_height - pad)


## The part of this control not covered by the notch or home indicator,
## in viewport units. On desktop the whole window is safe.
func _safe_rect() -> Rect2:
	var full := Rect2(Vector2.ZERO, size)
	if not OS.has_feature("mobile"):
		return full
	var window_size := Vector2(DisplayServer.window_get_size())
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		return full
	var to_viewport := size / window_size
	var safe := Rect2(DisplayServer.get_display_safe_area())
	return Rect2(safe.position * to_viewport, safe.size * to_viewport).intersection(full)


func _snap_player() -> void:
	if player == null:
		return
	player.stop()
	player.radius = board.tile_size * 0.32
	player.position = board.cell_center(state.player_pos)


func _on_cell_tapped(cell: Vector2i) -> void:
	if player.is_moving():
		return
	var path := state.find_path(state.player_pos, cell)
	if path.is_empty():
		return
	state.player_pos = cell
	var points: Array[Vector2] = []
	for step in path:
		points.append(board.cell_center(step))
	player.walk(points)
