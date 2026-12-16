class_name SpellSlot
extends Control
## One spell slot in the bar under the grid. Shows the spell's name, mana
## cost and whether it can be cast. Press and drag from it onto the grid to
## cast: the slot reports the drag, the battle decides what it means.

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

const ELEMENT_COLORS := {
	&"fire": Color("#ff7043"),
	&"water": Color("#4fa3e0"),
}


## The spell's colour: its element, or its role when it has none.
static func accent(p_spell: SpellData) -> Color:
	if ELEMENT_COLORS.has(p_spell.element):
		return ELEMENT_COLORS[p_spell.element]
	return ROLE_COLORS.get(p_spell.role, TEXT)


## Index in the combat state's equipped spells (-1 for the ultimate slot).
@export var index := -1
## Shown when the slot has no spell (the ultimate, for now).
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
var held := false:
	set(value):
		held = value
		queue_redraw()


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
	var rect := Rect2(Vector2.ZERO, size).grow(-size.x * 0.03)
	var box := StyleBoxFlat.new()
	box.bg_color = BACKGROUND
	box.set_corner_radius_all(int(size.x * 0.1))
	var font := get_theme_default_font()
	var line := maxf(12.0, size.y * 0.15)
	if spell == null:
		box.bg_color = BACKGROUND.darkened(0.35)
		draw_style_box(box, rect)
		_text(font, empty_label, rect.position.y + rect.size.y * 0.5 + line * 0.35, line, TEXT_DIM, rect)
		return
	var is_ready := blocker == ""
	box.border_width_top = int(size.y * 0.07)
	box.border_color = accent(spell)
	if held:
		box.set_border_width_all(int(size.y * 0.05))
		box.border_color = TEXT
	if not is_ready:
		box.bg_color = BACKGROUND.darkened(0.3)
	draw_style_box(box, rect)
	var color := TEXT if is_ready else TEXT_DIM
	_text(font, spell.display_name, rect.position.y + rect.size.y * 0.38, line * 1.1, color, rect)
	_text(font, "%d mana · %s" % [spell.mana_cost, spell.range_text()], rect.position.y + rect.size.y * 0.62, line * 0.85, color, rect)
	_text(font, "Ready" if is_ready else blocker, rect.position.y + rect.size.y * 0.85, line * 0.8, Color("#7ed37b") if is_ready else Color("#e0a35a"), rect)


## Centred text, shrunk to fit the slot's width.
func _text(font: Font, text: String, baseline: float, font_size: float, color: Color, rect: Rect2) -> void:
	var room := rect.size.x * 0.9
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size)).x
	if width > room:
		font_size *= room / width
	draw_string(font, Vector2(rect.position.x, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, int(font_size), color)
