extends Control
## Battle screen. Owns the CombatState, lays the screen out inside the phone's
## safe area (notch, home bar), turns drags into moves and spells, and plays
## back the events the state returns.
##
## Moving: press on your character, drag to a blue tile, release.
## Casting: press on a spell slot, drag onto a highlighted tile, release.
## Releasing anywhere else cancels.

enum Mode { IDLE, DRAG_MOVE, DRAG_SPELL, BUSY }

const PLAYER_COLOR := Color("#f2c14e")
const ENEMY_COLOR := Color("#e0524a")
const EVENT_PAUSE := 0.15

@export var columns := 5
@export var rows := 7
@export var obstacles: Array[Vector2i] = [Vector2i(1, 2), Vector2i(3, 4)]
@export var player_start := Vector2i(2, 6)
@export var enemy_start := Vector2i(2, 0)
## The three equipped spells, in slot order.
@export var spells: Array[SpellData] = []
## Share of the safe height used by the turn display at the top.
@export_range(0.0, 0.2) var top_bar_ratio := 0.06
## Share of the safe height reserved under the grid for stats and spells.
@export_range(0.0, 0.5) var bottom_bar_ratio := 0.3

var state: CombatState
var mode := Mode.IDLE
var player: Pawn
var enemy: Pawn
var ghost: Pawn
## Where a pushed unit would end up, shown while aiming a push.
var push_ghost: Pawn
var _spell_index := -1

@onready var board: Board = %Board
@onready var top_bar: Control = %TopBar
@onready var turn_label: Label = %TurnLabel
@onready var bottom_bar: Control = %BottomBar
@onready var stats_label: Label = %StatsLabel
@onready var end_turn_button: Button = %EndTurnButton
@onready var slots: Array[SpellSlot] = [%Slot1, %Slot2, %Slot3, %UltimateSlot]
@onready var spell_cursor: SpellCursor = %SpellCursor
@onready var game_over: Control = %GameOver
@onready var result_label: Label = %ResultLabel
@onready var restart_button: Button = %RestartButton


func _ready() -> void:
	board.layout_changed.connect(_snap_pawns)
	board.drag_started.connect(_on_board_drag_started)
	board.drag_moved.connect(_on_board_drag_moved)
	board.drag_ended.connect(_on_board_drag_ended)
	for slot in slots:
		slot.drag_started.connect(_on_slot_drag_started)
		slot.drag_moved.connect(_on_slot_drag_moved)
		slot.drag_ended.connect(_on_slot_drag_ended)
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	restart_button.pressed.connect(new_battle)
	new_battle()
	_layout()


func new_battle() -> void:
	state = CombatState.new_battle(GridState.new(columns, rows, obstacles), player_start, enemy_start, spells)
	mode = Mode.IDLE
	for pawn in [player, enemy, ghost, push_ghost]:
		if pawn != null:
			pawn.free()
	player = null
	enemy = null
	ghost = null
	push_ghost = null
	board.setup(state.grid)
	enemy = _make_pawn(ENEMY_COLOR, Pawn.Shape.DIAMOND)
	player = _make_pawn(PLAYER_COLOR, Pawn.Shape.CIRCLE)
	ghost = _make_pawn(PLAYER_COLOR, Pawn.Shape.CIRCLE)
	ghost.ghost = true
	push_ghost = _make_pawn(ENEMY_COLOR, Pawn.Shape.DIAMOND)
	push_ghost.ghost = true
	push_ghost.hide()
	ghost.hide()
	for slot in slots:
		var has_spell := slot.index >= 0 and slot.index < state.spells.size()
		slot.spell = state.spells[slot.index] if has_spell else null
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
	push_ghost.radius = board.tile_size * 0.32
	spell_cursor.chip_radius = board.tile_size * 0.26
	spell_cursor.card_rect = top_bar.get_global_rect()


# --- Display --------------------------------------------------------------

## Syncs everything on screen with the state (outside of animations).
func _refresh() -> void:
	board.show_danger(state.telegraph)
	player.max_hp = state.player.max_hp
	player.hp = state.player.hp
	enemy.max_hp = state.enemy.max_hp
	enemy.hp = state.enemy.hp
	_refresh_hud()


func _refresh_hud() -> void:
	var whose := "Your turn"
	if state.is_over():
		whose = "Fight over"
	elif state.phase == CombatState.Phase.ENEMY:
		whose = "Enemy turn"
	turn_label.text = "Turn %d   ·   %s" % [state.turn, whose]
	stats_label.text = "HP %d/%d   ·   MP %d/%d\nMana %d/%d" % [
		state.player.hp, state.player.max_hp, state.player.mp, state.player.max_mp,
		state.player.mana, state.player.max_mana]
	end_turn_button.disabled = mode != Mode.IDLE or state.phase != CombatState.Phase.PLAYER
	for slot in slots:
		if slot.spell != null:
			slot.blocker = state.cast_blocker(slot.index)
	match state.phase:
		CombatState.Phase.WON:
			result_label.text = "Victory\nEnemy defeated on turn %d" % state.turn
			game_over.show()
		CombatState.Phase.LOST:
			result_label.text = "Defeat"
			game_over.show()
		_:
			game_over.hide()


# --- Moving: drag from the character --------------------------------------

func _on_board_drag_started(cell: Vector2i, local_pos: Vector2) -> void:
	if mode != Mode.IDLE or state.phase != CombatState.Phase.PLAYER:
		return
	if cell != state.player.pos:
		return
	mode = Mode.DRAG_MOVE
	board.show_reachable(state.reachable_for_player().keys())
	ghost.position = local_pos
	ghost.show()


func _on_board_drag_moved(cell: Vector2i, local_pos: Vector2) -> void:
	if mode != Mode.DRAG_MOVE:
		return
	ghost.position = local_pos
	var path := state.path_for_player(cell)
	board.show_path(path)
	board.show_target(cell if not path.is_empty() else Board.NO_CELL)


func _on_board_drag_ended(cell: Vector2i, _local_pos: Vector2) -> void:
	if mode != Mode.DRAG_MOVE:
		return
	ghost.hide()
	board.clear_preview()
	var path := state.move_player(cell)
	if path.is_empty():
		mode = Mode.IDLE
		_refresh_hud()
		return
	mode = Mode.BUSY
	_refresh_hud()
	await player.walk(_points(path))
	mode = Mode.IDLE
	_refresh()


# --- Casting: drag from a spell slot --------------------------------------

func _on_slot_drag_started(slot: SpellSlot, global_pos: Vector2) -> void:
	if mode != Mode.IDLE or slot.spell == null or state.cast_blocker(slot.index) != "":
		return
	mode = Mode.DRAG_SPELL
	_spell_index = slot.index
	board.show_range(state.cells_in_range(_spell_index))
	turn_label.hide() # the aiming card takes the top bar
	_aim(global_pos)


func _on_slot_drag_moved(_slot: SpellSlot, global_pos: Vector2) -> void:
	if mode != Mode.DRAG_SPELL:
		return
	_aim(global_pos)


func _on_slot_drag_ended(_slot: SpellSlot, global_pos: Vector2) -> void:
	if mode != Mode.DRAG_SPELL:
		return
	_clear_aim()
	var events := state.cast(_spell_index, board.cell_at_global(global_pos))
	_spell_index = -1
	if events.is_empty():
		mode = Mode.IDLE
		_refresh_hud()
		return
	await _play_all(events)


## Updates the card under the finger and the preview on the grid for the
## spell being aimed at the tile under `global_pos`.
func _aim(global_pos: Vector2) -> void:
	var spell := state.spells[_spell_index]
	var cell := board.cell_at_global(global_pos)
	var events := state.preview_cast(_spell_index, cell)
	player.preview_damage = 0
	enemy.preview_damage = 0
	push_ghost.hide()
	board.show_path([])
	if events.is_empty():
		board.show_area([])
		board.show_target(Board.NO_CELL)
		spell_cursor.point_at(global_pos, spell, _why_not(cell), false)
		return
	board.show_area(state.area_cells(_spell_index, cell))
	board.show_target(cell)
	var damage := {"player": 0, "enemy": 0}
	var detail := ""
	for event in events:
		match event["type"]:
			"damage":
				damage[event["who"]] += event["amount"]
			"push":
				var path: Array = event["path"]
				board.show_path(path)
				if not path.is_empty():
					push_ghost.position = board.cell_center(path.back())
					push_ghost.show()
				detail = "Blocked" if path.is_empty() else "Slides %d" % path.size()
	player.preview_damage = damage["player"]
	enemy.preview_damage = damage["enemy"]
	if damage["enemy"] > 0:
		var hit := "%d damage" % damage["enemy"]
		detail = hit if detail == "" else "%s · %s" % [detail, hit]
	if detail == "":
		detail = "No target hit"
	spell_cursor.point_at(global_pos, spell, detail, true)


func _why_not(cell: Vector2i) -> String:
	if cell == Board.NO_CELL:
		return "Drop on the grid"
	if not state.cells_in_range(_spell_index).has(cell):
		return "Out of range"
	if state.spells[_spell_index].needs_unit_target:
		return "Needs a unit"
	return "Can't cast here"


func _clear_aim() -> void:
	board.clear_preview()
	spell_cursor.hide()
	turn_label.show()
	push_ghost.hide()
	player.preview_damage = 0
	enemy.preview_damage = 0


# --- Enemy turn -----------------------------------------------------------

func _on_end_turn_pressed() -> void:
	if mode != Mode.IDLE or state.phase != CombatState.Phase.PLAYER:
		return
	var label := "Turn %d   ·   Enemy turn" % state.turn
	await _play_all(state.end_player_turn(), label)


# --- Event playback -------------------------------------------------------

## Plays events in order with input locked. `label` overrides the turn
## display meanwhile (the state has already moved on to the next turn).
func _play_all(events: Array[Dictionary], label := "") -> void:
	mode = Mode.BUSY
	_refresh_hud()
	if label != "":
		turn_label.text = label
	for event in events:
		await _play(event)
	mode = Mode.IDLE
	_refresh()


func _play(event: Dictionary) -> void:
	match event["type"]:
		"cast":
			board.flash(event["cells"])
			await _wait(0.3)
		"attack":
			board.show_danger([])
			board.flash(event["cells"])
			await _wait(0.3)
		"damage":
			var pawn := player if event["who"] == "player" else enemy
			pawn.hp = event["hp"]
			pawn.hit()
			await _wait(0.25)
		"push":
			var pawn := player if event["who"] == "player" else enemy
			await pawn.walk(_points(event["path"]))
		"enemy_move":
			await enemy.walk(_points(event["path"]))
		"announce":
			board.show_danger(event["cells"])
	await _wait(EVENT_PAUSE)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _points(path: Array) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for cell in path:
		points.append(board.cell_center(cell))
	return points
