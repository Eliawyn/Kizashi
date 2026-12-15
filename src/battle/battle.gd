extends Control
## Battle screen. Owns the CombatState, lays the screen out inside the phone's
## safe area (notch, home bar), turns drags into moves and plays back the
## events of the enemy turn.
##
## Moving: press on your character, drag to a blue tile, release.
## Releasing anywhere else cancels.

enum Mode { IDLE, DRAG_MOVE, BUSY }

const PLAYER_COLOR := Color("#f2c14e")
const ENEMY_COLOR := Color("#e0524a")
const EVENT_PAUSE := 0.25

@export var columns := 5
@export var rows := 7
@export var obstacles: Array[Vector2i] = [Vector2i(1, 2), Vector2i(3, 4)]
@export var player_start := Vector2i(2, 6)
@export var enemy_start := Vector2i(2, 0)
@export var turns_to_survive := 8
## Share of the safe height used by the turn display at the top.
@export_range(0.0, 0.2) var top_bar_ratio := 0.07
## Share of the safe height reserved under the grid for actions and spells.
@export_range(0.0, 0.4) var bottom_bar_ratio := 0.18

var state: CombatState
var mode := Mode.IDLE
var player: Pawn
var enemy: Pawn
var ghost: Pawn
var _reach := {}

@onready var board: Board = %Board
@onready var top_bar: Control = %TopBar
@onready var turn_label: Label = %TurnLabel
@onready var bottom_bar: Control = %BottomBar
@onready var stats_label: Label = %StatsLabel
@onready var end_turn_button: Button = %EndTurnButton
@onready var game_over: Control = %GameOver
@onready var result_label: Label = %ResultLabel
@onready var restart_button: Button = %RestartButton


func _ready() -> void:
	board.layout_changed.connect(_snap_pawns)
	board.drag_started.connect(_on_drag_started)
	board.drag_moved.connect(_on_drag_moved)
	board.drag_ended.connect(_on_drag_ended)
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	restart_button.pressed.connect(new_battle)
	new_battle()
	_layout()


func new_battle() -> void:
	state = CombatState.new_battle(GridState.new(columns, rows, obstacles), player_start, enemy_start)
	state.turns_to_survive = turns_to_survive
	mode = Mode.IDLE
	for pawn in [player, enemy, ghost]:
		if pawn != null:
			pawn.free()
	player = null
	enemy = null
	ghost = null
	board.setup(state.grid)
	enemy = _make_pawn(ENEMY_COLOR, Pawn.Shape.DIAMOND)
	player = _make_pawn(PLAYER_COLOR, Pawn.Shape.CIRCLE)
	ghost = _make_pawn(PLAYER_COLOR, Pawn.Shape.CIRCLE)
	ghost.ghost = true
	ghost.hide()
	_snap_pawns()
	_refresh()


func _make_pawn(color: Color, shape: Pawn.Shape) -> Pawn:
	var pawn := Pawn.new()
	pawn.color = color
	pawn.shape = shape
	board.add_child(pawn)
	return pawn


# --- Layout ---------------------------------------------------------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_layout()


func _layout() -> void:
	var safe := _safe_rect()
	var pad := roundf(safe.size.x * 0.04)
	var top_height := roundf(safe.size.y * top_bar_ratio)
	var bottom_height := roundf(safe.size.y * bottom_bar_ratio)
	var inner_width := safe.size.x - pad * 2.0
	top_bar.position = safe.position + Vector2(pad, pad)
	top_bar.size = Vector2(inner_width, top_height)
	board.position = Vector2(safe.position.x + pad, top_bar.position.y + top_height)
	board.size = Vector2(inner_width, safe.end.y - bottom_height - pad - board.position.y)
	bottom_bar.position = Vector2(safe.position.x + pad, safe.end.y - bottom_height)
	bottom_bar.size = Vector2(inner_width, bottom_height - pad)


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


func _snap_pawns() -> void:
	if state == null or player == null:
		return
	for pair in [[player, state.player], [enemy, state.enemy]]:
		var pawn: Pawn = pair[0]
		var unit: Unit = pair[1]
		pawn.stop()
		pawn.radius = board.tile_size * 0.32
		pawn.position = board.cell_center(unit.pos)
	ghost.radius = board.tile_size * 0.32


# --- Display --------------------------------------------------------------

func _refresh() -> void:
	board.show_danger(state.telegraph)
	player.max_hp = state.player.max_hp
	player.hp = state.player.hp
	enemy.max_hp = state.enemy.max_hp
	enemy.hp = state.enemy.hp
	var whose := "Your turn"
	if state.phase == CombatState.Phase.ENEMY:
		whose = "Enemy turn"
	elif state.phase != CombatState.Phase.PLAYER:
		whose = "Fight over"
	turn_label.text = "Turn %d / %d   ·   %s" % [state.turn, state.turns_to_survive, whose]
	stats_label.text = "HP %d / %d\nMP %d / %d" % [state.player.hp, state.player.max_hp, state.player.mp, state.player.max_mp]
	end_turn_button.disabled = mode != Mode.IDLE or state.phase != CombatState.Phase.PLAYER
	match state.phase:
		CombatState.Phase.WON:
			result_label.text = "Victory\nYou survived %d turns" % state.turns_to_survive
			game_over.show()
		CombatState.Phase.LOST:
			result_label.text = "Defeat"
			game_over.show()
		_:
			game_over.hide()


# --- Moving by drag -------------------------------------------------------

func _on_drag_started(cell: Vector2i, local_pos: Vector2) -> void:
	if mode != Mode.IDLE or state.phase != CombatState.Phase.PLAYER:
		return
	if cell != state.player.pos:
		return
	mode = Mode.DRAG_MOVE
	_reach = state.reachable_for_player()
	board.show_reachable(_reach.keys())
	ghost.position = local_pos
	ghost.show()


func _on_drag_moved(cell: Vector2i, local_pos: Vector2) -> void:
	if mode != Mode.DRAG_MOVE:
		return
	ghost.position = local_pos
	var path := state.path_for_player(cell)
	board.show_path(path)
	board.show_target(cell if not path.is_empty() else Board.NO_CELL)


func _on_drag_ended(cell: Vector2i, _local_pos: Vector2) -> void:
	if mode != Mode.DRAG_MOVE:
		return
	ghost.hide()
	board.clear_preview()
	var path := state.move_player(cell)
	if path.is_empty():
		mode = Mode.IDLE
		_refresh()
		return
	mode = Mode.BUSY
	_refresh()
	await player.walk(_points(path))
	mode = Mode.IDLE
	_refresh()


# --- Enemy turn -----------------------------------------------------------

func _on_end_turn_pressed() -> void:
	if mode != Mode.IDLE or state.phase != CombatState.Phase.PLAYER:
		return
	mode = Mode.BUSY
	_refresh()
	turn_label.text = "Turn %d / %d   ·   Enemy turn" % [state.turn, state.turns_to_survive]
	var events := state.end_player_turn()
	for event in events:
		await _play(event)
	mode = Mode.IDLE
	_refresh()


func _play(event: Dictionary) -> void:
	match event["type"]:
		"attack":
			board.show_danger([])
			board.flash(event["cells"])
			if event["hit_player"]:
				player.hp = event["player_hp"]
				player.hit()
			await get_tree().create_timer(0.45).timeout
		"enemy_move":
			await enemy.walk(_points(event["path"]))
		"announce":
			board.show_danger(event["cells"])
	await get_tree().create_timer(EVENT_PAUSE).timeout


func _points(path: Array) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for cell in path:
		points.append(board.cell_center(cell))
	return points
