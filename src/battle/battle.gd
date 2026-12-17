extends Control
## Battle screen. Owns the CombatState, lays the screen out inside the phone's
## safe area (notch, home bar), turns drags into moves and spells, and plays
## back the events the state returns.
##
## Moving: press on your character, drag to a blue tile, release.
## Casting: press on a spell slot, drag onto a highlighted tile, release.
## Releasing anywhere else cancels.
##
## A run: tap to start on the home screen, then one fight per enemy in
## `enemies`, in order, each one tougher. You start with the basic
## `starter_spells`; each won fight opens the reward screen with two
## spells of the next tier (take one in place of an equipped spell, or
## skip). Health is full at the start of every fight. Each fight opens
## with a card naming the enemy, until tapped. Losing offers to retry the
## fight or go back to the home screen.

enum Mode { IDLE, DRAG_MOVE, DRAG_SPELL, BUSY }

const PLAYER_COLOR := Color("#f2c14e")
const ENEMY_COLOR := Color("#e0524a")
const EVENT_PAUSE := 0.15

@export var columns := 7
@export var rows := 9
## Share of the grid covered by rocks (see MapGen); each fight gets its
## own map, generated from the run's seed.
@export_range(0.0, 0.3) var rock_density := 0.18
@export var player_start := Vector2i(3, 8)
@export var enemy_start := Vector2i(3, 0)
## The three spells every run starts with, in slot order.
@export var starter_spells: Array[SpellData] = []
## Spells the rewards offer, by their tier.
@export var spell_pool: Array[SpellData] = []
## The ultimate in its own slot, unlocked by its element pips.
@export var ultimate_spell: SpellData
## The fights of a run, in order.
@export var enemies: Array[EnemyData] = []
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
var _move_preview_cell := Board.NO_CELL
## The equipped spells, in slot order.
var spells: Array[SpellData] = []
## Index of the current fight in `enemies`.
var fight := 0
## Picked when a run starts; fight N's map comes from run_seed + N, so a
## retried fight keeps its map.
var run_seed := 0
## Set once the end of the fight has been handled (reward opened).
var _fight_done := false
## Enemy intro: a dimmed screen with a card; a tap dismisses it.
var _intro: Control
var _intro_card: Label

@onready var board: Board = %Board
@onready var background: Night = $Background
@onready var top_bar: Control = %TopBar
@onready var turn_label: Label = %TurnLabel
@onready var bottom_bar: Control = %BottomBar
@onready var stats_label: Vitals = %StatsLabel
@onready var end_turn_button: Button = %EndTurnButton
@onready var slots: Array[SpellSlot] = [%Slot1, %Slot2, %Slot3, %UltimateSlot]
@onready var spell_cursor: SpellCursor = %SpellCursor
@onready var game_over: Control = %GameOver
@onready var result_label: Label = %ResultLabel
@onready var restart_button: Button = %RestartButton
@onready var change_spells_button: Button = %ChangeSpellsButton
@onready var home: Home = %Home
@onready var reward: Reward = %Reward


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
	turn_label.add_theme_font_override("font", Ink.title_font())
	result_label.add_theme_font_override("font", Ink.title_font())
	for button in [end_turn_button, restart_button, change_spells_button]:
		button.add_theme_font_override("font", Ink.title_font())
	restart_button.pressed.connect(new_battle)
	change_spells_button.pressed.connect(_open_home)
	home.started.connect(_start_run)
	reward.finished.connect(_on_reward_finished)
	_make_intro()
	spells = starter_spells.duplicate()
	new_battle()
	_layout()
	_open_home()


func _open_home() -> void:
	game_over.hide()
	_intro.hide()
	home.show()


func _start_run() -> void:
	home.hide()
	spells = starter_spells.duplicate()
	fight = 0
	run_seed = randi()
	new_battle()


func _on_reward_finished(picked: Array[SpellData]) -> void:
	spells = picked
	reward.hide()
	fight += 1
	new_battle()


func _enemy_data() -> EnemyData:
	if enemies.is_empty():
		return null
	return enemies[fight % enemies.size()]


func new_battle() -> void:
	var enemy_data := _enemy_data()
	var rocks := MapGen.generate(columns, rows, player_start, enemy_start, run_seed + fight * 101, rock_density)
	state = CombatState.new_battle(GridState.new(columns, rows, rocks), player_start, enemy_start, spells, enemy_data, ultimate_spell)
	mode = Mode.IDLE
	_fight_done = false
	for pawn in [player, enemy, ghost, push_ghost]:
		if pawn != null:
			pawn.free()
	player = null
	enemy = null
	ghost = null
	push_ghost = null
	board.setup(state.grid)
	var enemy_color := enemy_data.color if enemy_data != null else ENEMY_COLOR
	var enemy_shape: Pawn.Shape = Pawn.SHAPE_NAMES.get(enemy_data.shape, Pawn.Shape.DIAMOND) if enemy_data != null else Pawn.Shape.DIAMOND
	var enemy_kind: StringName = enemy_data.id if enemy_data != null else &"brute"
	enemy = _make_pawn(enemy_color, enemy_shape, enemy_kind)
	player = _make_pawn(PLAYER_COLOR, Pawn.Shape.CIRCLE, &"player")
	ghost = _make_pawn(PLAYER_COLOR, Pawn.Shape.CIRCLE, &"player")
	ghost.ghost = true
	push_ghost = _make_pawn(enemy_color, enemy_shape, enemy_kind)
	push_ghost.ghost = true
	push_ghost.hide()
	push_ghost.preview_damage = -1
	ghost.hide()
	board.intent.source = enemy
	board.move_child(board.intent, -1)
	for slot in slots:
		slot.spell = state.spell_at(slot.index)
	_snap_pawns()
	_refresh()
	if enemy_data != null and not home.visible and board.size.x > 0.0:
		_show_intro(enemy_data)


# --- Fight intro ----------------------------------------------------------

## Built once: a full-screen dim that swallows input, with a card over
## the grid. Tapping anywhere closes it.
func _make_intro() -> void:
	_intro = Control.new()
	_intro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro.mouse_filter = Control.MOUSE_FILTER_STOP
	_intro.gui_input.connect(_on_intro_input)
	var dim := ColorRect.new()
	dim.color = Color(Ink.SHADOW, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_child(dim)
	_intro_card = SpellCards.title("", 42, SpellCards.TEXT)
	_intro_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Ink.PANEL, 0.96)
	box.set_corner_radius_all(14)
	box.set_border_width_all(3)
	box.border_color = Color(Ink.GOLD, 0.8)
	box.shadow_color = Color(Ink.SHADOW, 0.6)
	box.shadow_size = 12
	box.shadow_offset = Vector2(6, 10)
	box.set_content_margin_all(40)
	_intro_card.add_theme_stylebox_override("normal", box)
	_intro.add_child(_intro_card)
	_intro.hide()
	add_child(_intro)
	move_child(_intro, spell_cursor.get_index())


## "Fight 2/4", the enemy's name in its colour and how it attacks.
func _show_intro(data: EnemyData) -> void:
	_intro_card.text = "Omen %d of %d\n\n%s\n%s\n\nTap to face it" % [fight + 1, enemies.size(), data.display_name.to_upper(), data.description]
	var card_size := Vector2(board.size.x * 0.88, board.size.y * 0.36)
	_intro_card.size = card_size
	# Measured again now that it has its width (else it keeps the height
	# of a one-word-per-line wrap).
	_intro_card.update_minimum_size()
	_intro_card.size = card_size
	_intro_card.position = board.position + (board.size - _intro_card.size) / 2.0
	_intro.show()


func _on_intro_input(event: InputEvent) -> void:
	if SpellCards.is_tap(event):
		_intro.accept_event()
		_intro.hide()


func _make_pawn(color: Color, shape: Pawn.Shape, kind: StringName) -> Pawn:
	var pawn := Pawn.new()
	pawn.color = color
	pawn.shape = shape
	pawn.kind = kind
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
		pawn.radius = board.front_unit * 0.3
		pawn.position = board.cell_center(unit.pos)
	ghost.radius = board.front_unit * 0.3
	push_ghost.radius = board.front_unit * 0.3
	background.horizon = board.position.y + board.back_y
	background.show_moon = false
	background.show_torii = false
	spell_cursor.chip_radius = board.tile_size * 0.26
	spell_cursor.card_rect = top_bar.get_global_rect()


# --- Display --------------------------------------------------------------

## Syncs everything on screen with the state (outside of animations).
func _refresh() -> void:
	board.show_danger(state.telegraph)
	board.show_danger_later(state.telegraph_later)
	board.show_ground(state.ground)
	player.max_hp = state.player.max_hp
	player.hp = state.player.hp
	player.burn = state.player.statuses.get(CombatState.BURN, 0)
	enemy.max_hp = state.enemy.max_hp
	enemy.hp = state.enemy.hp
	enemy.burn = state.enemy.statuses.get(CombatState.BURN, 0)
	_face_each_other()
	_refresh_hud()


## Both characters look toward each other (unless lined up vertically).
func _face_each_other() -> void:
	var dx := state.enemy.pos.x - state.player.pos.x
	if dx != 0:
		player.facing = signf(dx)
		enemy.facing = -signf(dx)


func _refresh_hud() -> void:
	var whose := "Turn %d" % state.turn
	if state.is_over():
		whose = "Fight over"
	elif state.phase == CombatState.Phase.ENEMY:
		whose = "Enemy turn"
	turn_label.text = "%s   ·   %s" % [_fight_name(), whose]
	turn_label.add_theme_color_override("font_color", Ink.VERMILION if state.phase == CombatState.Phase.ENEMY else Ink.TEXT)
	stats_label.set_values(state.player.hp, state.player.max_hp, state.player.mana, state.player.max_mana,
		state.player.mp, state.player.max_mp, _passive_text())
	end_turn_button.disabled = mode != Mode.IDLE or state.phase != CombatState.Phase.PLAYER
	for slot in slots:
		if slot.spell != null:
			slot.blocker = state.cast_blocker(slot.index)
		if slot.index == CombatState.ULTIMATE:
			slot.pips = state.pips()
	match state.phase:
		CombatState.Phase.WON:
			if mode != Mode.BUSY and not _fight_done:
				_fight_done = true
				_on_fight_won()
		CombatState.Phase.LOST:
			result_label.text = "Defeat\n%s" % _fight_name()
			restart_button.text = "Retry fight"
			restart_button.show()
			change_spells_button.text = "Home"
			game_over.show()
		_:
			game_over.hide()


## "Fight 2/4 · Archer".
func _fight_name() -> String:
	var data := _enemy_data()
	if data == null:
		return "Fight"
	return "Fight %d/%d · %s" % [fight + 1, enemies.size(), data.display_name]


## A short beat on the won grid, then the reward, or the end of the run.
func _on_fight_won() -> void:
	await _wait(0.6)
	if fight + 1 >= enemies.size():
		result_label.text = "Run cleared!\n%d fights won" % enemies.size()
		restart_button.hide()
		change_spells_button.text = "Home"
		game_over.show()
		return
	reward.open(spell_pool, spells, "Fight %d won" % (fight + 1), fight + 1)


## What the passives do right now, in numbers: how hard the enemy's
## attack would hit you here, and at contact when that differs.
func _passive_text() -> String:
	var text := "Its blow: %d" % state.damage_to_player(state.enemy_damage)
	var contact := 0
	for spell in state.spells:
		if spell.passive_armor_needs_contact:
			contact += spell.passive_armor
	var in_contact := CombatState._distance(state.player.pos, state.enemy.pos) <= 1
	if contact > 0 and not in_contact:
		var at_contact := maxi(1, state.enemy_damage + state.player_fragility() - state.player_armor() - contact)
		text += "  (%d at contact)" % at_contact
	elif contact > 0:
		text += "  (guarded)"
	if not state.player_visible():
		text += "  ·  hidden"
	return text


# --- Moving: drag from the character --------------------------------------

func _on_board_drag_started(cell: Vector2i, local_pos: Vector2) -> void:
	if mode != Mode.IDLE or state.phase != CombatState.Phase.PLAYER:
		return
	if cell != state.player.pos:
		return
	mode = Mode.DRAG_MOVE
	board.show_reachable(state.reachable_for_player().keys())
	ghost.position = local_pos
	ghost.preview_damage = -1
	_move_preview_cell = Board.NO_CELL
	ghost.show()


func _on_board_drag_moved(cell: Vector2i, local_pos: Vector2) -> void:
	if mode != Mode.DRAG_MOVE:
		return
	ghost.position = local_pos
	var path := state.path_for_player(cell)
	board.show_path(path)
	board.show_target(cell if not path.is_empty() else Board.NO_CELL)
	# What ending the turn on this tile would cost (tiles crossed, the
	# announced attack with passives, burn, the tile next turn).
	if cell != _move_preview_cell:
		_move_preview_cell = cell
		var valid := not path.is_empty() or cell == state.player.pos
		ghost.preview_damage = state.preview_move_damage(cell) if valid else -1


func _on_board_drag_ended(cell: Vector2i, _local_pos: Vector2) -> void:
	if mode != Mode.DRAG_MOVE:
		return
	ghost.hide()
	board.clear_preview()
	var events := state.move(cell)
	if events.is_empty():
		mode = Mode.IDLE
		_refresh_hud()
		return
	await _play_all(events)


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
	var spell := state.spell_at(_spell_index)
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
	var extras: Array[String] = []
	for event in events:
		match event["type"]:
			"damage":
				damage[event["who"]] += event["amount"]
			"status":
				if event["turns"] > 0:
					extras.append("Burns %d" % event["turns"])
				else:
					extras.append("Puts out burn")
			"steam":
				extras.append("Steam ×%d" % event["cells"].size())
			"move":
				extras.append("Jump")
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
	for extra in extras:
		detail = extra if detail == "" else "%s · %s" % [detail, extra]
	if detail == "":
		detail = "No target hit"
	spell_cursor.point_at(global_pos, spell, detail, true)


func _why_not(cell: Vector2i) -> String:
	if cell == Board.NO_CELL:
		return "Drop on the grid"
	var spell := state.spell_at(_spell_index)
	if not state.cells_in_range(_spell_index).has(cell):
		var distance := CombatState._distance(state.player.pos, cell)
		if distance >= spell.min_range and distance <= spell.max_range and not state.grid.is_obstacle(cell):
			return "Steam blocks sight"
		return "Out of range"
	if spell.requires_target_status == CombatState.BURN:
		return "Needs a burning enemy"
	if spell.needs_unit_target:
		return "Needs a unit"
	if spell.effect == SpellData.Effect.JUMP:
		return "Needs an empty tile"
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
			var spell := state.spell_at(event["spell"])
			var cells: Array = event["cells"]
			if spell != null and spell.effect != SpellData.Effect.JUMP and not cells.is_empty():
				var to := Vector2.ZERO
				for cell: Vector2i in cells:
					to += board.cell_center(cell)
				to /= cells.size()
				await Fx.bolt(board, player.position + Vector2(0, -board.tile_size * 0.2), to, SpellSlot.accent(spell), board.tile_size * 0.07)
			board.flash(event["cells"])
			await _wait(0.25)
		"move":
			await player.walk(_points(event["path"]))
		"status":
			var pawn := player if event["who"] == "player" else enemy
			if event["status"] == CombatState.BURN:
				pawn.burn = event["turns"]
		"ground":
			board.set_ground(event["cell"], event["kind"], event["turns"])
			return # many at once: no pause
		"steam":
			board.flash(event["cells"])
			await _wait(0.3)
		"attack":
			var cells: Array = event["cells"]
			board.show_danger([])
			if not cells.is_empty() and state.enemy.is_alive():
				var to := Vector2.ZERO
				for cell: Vector2i in cells:
					to += board.cell_center(cell)
				to /= cells.size()
				await Fx.bolt(board, enemy.position + Vector2(0, -board.tile_size * 0.2), to, Ink.VERMILION, board.tile_size * 0.08, 0.26)
			board.flash(event["cells"])
			await _wait(0.3)
		"damage":
			var pawn := player if event["who"] == "player" else enemy
			pawn.hp = event["hp"]
			pawn.hit()
			Fx.float_text(board, pawn.position + Vector2(0, -board.tile_size * 0.35), "-%d" % event["amount"], Ink.VERMILION, int(board.tile_size * 0.36))
			await _wait(0.25)
		"push":
			var pawn := player if event["who"] == "player" else enemy
			await pawn.walk(_points(event["path"]))
		"enemy_move":
			await enemy.walk(_points(event["path"]))
		"announce":
			board.show_danger(event["cells"])
			board.show_danger_later(event.get("later", []))
	await _wait(EVENT_PAUSE)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _points(path: Array) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for cell in path:
		points.append(board.cell_center(cell))
	return points
