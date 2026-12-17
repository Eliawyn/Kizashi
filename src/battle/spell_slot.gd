class_name SpellSlot
extends Control
## One spell in the hand under the grid, drawn as a small card (see
## Ink.draw_card): the four cards fan out a little, a pressed card lifts.
## Press and drag from it onto the grid to cast: the slot reports the
## drag, the battle decides what it means.

signal drag_started(slot: SpellSlot, global_pos: Vector2)
signal drag_moved(slot: SpellSlot, global_pos: Vector2)
signal drag_ended(slot: SpellSlot, global_pos: Vector2)

const BACKGROUND := Color("#2e3445")
const TEXT := Color("#f4f1e8")
const TEXT_DIM := Color("#8b93a7")
const ROLE_COLORS := {
	SpellData.Role.ATTACK: Color("#e07a5f"),
	SpellData.Role.AREA: Color("#f2a541"),
	SpellData.Role.PLACEMENT: Color("#4fb3a9"),
}

const ELEMENT_COLORS := Ink.ELEMENT


## The spell's colour: its element, or ink when it has none.
static func accent(p_spell: SpellData) -> Color:
	return Ink.spell_color(p_spell)


## Index in the combat state's equipped spells (CombatState.ULTIMATE for
## the ultimate slot, -1 for none).
@export var index := -1
## Shown when the slot has no spell.
@export var empty_label := ""

var spell: SpellData:
	set(value):
		spell = value
		queue_redraw()
## Why the spell cannot be cast right now, or "" when ready.
var blocker := "":
	set(value):
		blocker = value
		queue_redraw()
## Ultimate only: its element pips, [{element, filled}], drawn as dots
## that fill as matching spells are cast.
var pips: Array[Dictionary] = []:
	set(value):
		pips = value
		queue_redraw()
var held := false:
	set(value):
		held = value
		_settle()

## The card itself, a child so it can tilt (containers reset the slot's
## own rotation).
var _face: Control
var _lift := 0.0
var _time := 0.0


func _ready() -> void:
	_face = Control.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	add_child(_face)
	resized.connect(_place_face)
	_place_face()


func _process(delta: float) -> void:
	_time += delta
	if spell != null and not pips.is_empty() and blocker == "":
		_face.queue_redraw()


func queue_redraw_all() -> void:
	queue_redraw()
	if _face != null:
		_face.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW and _face != null:
		_face.queue_redraw()


## Card shape (about 5:7) at the bottom of the slot, tilted by its place
## in the hand.
func _place_face() -> void:
	if _face == null:
		return
	var h := minf(size.y, size.x / 0.72)
	var w := h * 0.72
	_face.size = Vector2(w, h) * 0.94
	_face.pivot_offset = _face.size / 2.0
	var n := 4.0
	var k := get_index() - (n - 1.0) / 2.0 # -1.5 .. 1.5
	_face.rotation = deg_to_rad(k * 3.5) * (1.0 - _lift)
	var arc := absf(k) * absf(k) * size.y * 0.025
	_face.position = Vector2((size.x - _face.size.x) / 2.0, size.y - _face.size.y - size.y * 0.02 + arc - _lift * size.y * 0.1)


func _settle() -> void:
	var t := create_tween()
	t.tween_method(func(v: float) -> void:
		_lift = v
		_place_face(), _lift, 1.0 if held else 0.0, 0.12)
	queue_redraw_all()


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if button.pressed:
			held = true
			drag_started.emit(self, button.global_position)
		elif held:
			held = false
			drag_ended.emit(self, button.global_position)
		return
	var motion := event as InputEventMouseMotion
	if motion != null and held:
		accept_event()
		drag_moved.emit(self, motion.global_position)


func _draw() -> void:
	pass


func _draw_face() -> void:
	var rect := Rect2(Vector2.ZERO, _face.size)
	var font := get_theme_default_font()
	if spell == null:
		var box := StyleBoxFlat.new()
		box.draw_center = false
		box.border_color = Color(Ink.GOLD, 0.25)
		box.set_border_width_all(2)
		box.set_corner_radius_all(int(rect.size.x * 0.09))
		_face.draw_style_box(box, rect)
		Ink.text_fit(_face, font, empty_label, Vector2(0, rect.size.y * 0.55), rect.size.x, rect.size.x * 0.13, Color(Ink.TEXT, 0.35))
		return
	var is_ready := blocker == ""
	var glow := 0.0
	if not pips.is_empty() and is_ready:
		glow = 0.6 + 0.4 * sin(_time * 3.0)
	var note := "" if is_ready or not pips.is_empty() else blocker
	Ink.draw_card(_face, rect, spell, font, note, not is_ready and pips.is_empty(), pips, glow)
	if held:
		var box := StyleBoxFlat.new()
		box.draw_center = false
		box.border_color = Ink.GOLD
		box.set_border_width_all(int(maxf(3.0, rect.size.x * 0.035)))
		box.set_corner_radius_all(int(rect.size.x * 0.09))
		_face.draw_style_box(box, rect.grow(rect.size.x * 0.02))
