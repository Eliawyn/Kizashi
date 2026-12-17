class_name Vitals
extends Control
## The player's numbers under the grid, as marks rather than text:
## health as pale strokes, mana as spirit lights, steps as lantern dots, and
## one dim line on how hard the enemy hits.

var hp := 0
var max_hp := 0
var mana := 0
var max_mana := 0
var mp := 0
var max_mp := 0
var note := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_values(p_hp: int, p_max_hp: int, p_mana: int, p_max_mana: int, p_mp: int, p_max_mp: int, p_note: String) -> void:
	hp = p_hp
	max_hp = p_max_hp
	mana = p_mana
	max_mana = p_max_mana
	mp = p_mp
	max_mp = p_max_mp
	note = p_note
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var h := size.y
	var fs := int(h * 0.24)
	var label_w := h * 0.78
	var y := h * 0.2
	# Health: one slanted stroke per point.
	_label(font, "Life", Vector2(0, y + fs * 0.36), fs)
	var stroke := h * 0.17
	var gap := minf(h * 0.085, (size.x - label_w - fs * 3.0) / maxf(1.0, max_hp))
	for i in max_hp:
		var x := label_w + i * gap
		var c := Ink.TEXT if i < hp else Color(Ink.TEXT, 0.12)
		draw_line(Vector2(x, y + stroke / 2.0), Vector2(x + stroke * 0.3, y - stroke / 2.0), c, maxf(3.0, h * 0.04), true)
	draw_string(font, Vector2(label_w + max_hp * gap + fs * 0.4, y + fs * 0.36), "%d" % hp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Ink.TEXT)
	# Mana drops, then steps.
	y = h * 0.52
	_label(font, "Mana", Vector2(0, y + fs * 0.36), fs)
	var r := h * 0.07
	for i in max_mana:
		var at := Vector2(label_w + r + i * r * 2.8, y)
		if i < mana:
			draw_circle(at, r * 2.0, Color(Ink.SPIRIT, 0.12))
			draw_circle(at, r, Ink.SPIRIT)
		else:
			draw_arc(at, r, 0.0, TAU, 20, Color(Ink.TEXT, 0.25), maxf(2.0, r * 0.25), true)
	var steps_x := label_w + max_mana * r * 2.8 + h * 0.25
	_label(font, "Steps", Vector2(steps_x, y + fs * 0.36), fs)
	var sx := steps_x + font.get_string_size("Steps", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + h * 0.12
	for i in max_mp:
		var at := Vector2(sx + i * r * 2.2, y)
		if i < mp:
			draw_circle(at, r * 0.7, Ink.LANTERN)
		else:
			draw_arc(at, r * 0.6, 0.0, TAU, 16, Color(Ink.TEXT, 0.25), maxf(2.0, r * 0.2), true)
	draw_string(font, Vector2(0, h * 0.86), note, HORIZONTAL_ALIGNMENT_LEFT, size.x, int(fs * 0.9), Ink.VERMILION)


func _label(font: Font, text: String, at: Vector2, fs: int) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Ink.TEXT_DIM)
