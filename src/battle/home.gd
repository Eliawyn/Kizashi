class_name Home
extends Control
## Title screen: night over the shrine, the omen's kanji 兆 burning in
## the mist, the game's name and "Tap to start". A tap anywhere starts a
## new run.

signal started

var _hint: Label
var _pulse: Tween
var _art: Control
var _time := 0.0
var _back: Night


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var back := Night.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.torii_scale = 0.56
	back.reflect = true
	add_child(back)
	back.resized.connect(func() -> void: back.horizon = back.size.y * 0.5)
	_back = back
	_art = Control.new()
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	add_child(_art)
	var rows := VBoxContainer.new()
	rows.set_anchors_preset(Control.PRESET_FULL_RECT)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 24)
	add_child(rows)
	var top := Control.new()
	top.custom_minimum_size = Vector2(0, 0)
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.size_flags_stretch_ratio = 2.2
	rows.add_child(top)
	var title := SpellCards.title("K I Z A S H I", 96, Ink.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title)
	var sub := SpellCards.title("You have seen your death.\nGo down, and change it.", 40, Ink.TEXT_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(sub)
	var bottom := Control.new()
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(bottom)
	_hint = SpellCards.title("Tap to begin", 50, Ink.LANTERN)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_hint)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 170)
	rows.add_child(gap)
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _process(delta: float) -> void:
	_time += delta
	if visible:
		_art.queue_redraw()


## The kanji 兆 (omen) glowing red inside the torii, breathing.
func _draw_art() -> void:
	var w := _art.size.x
	var gate := w * _back.torii_scale * 0.75
	var c := Vector2(w / 2.0, _back.horizon - gate * 0.36)
	var breathe := 0.8 + 0.2 * sin(_time * 1.4)
	Ink.glow(_art, c, w * 0.3, Ink.VERMILION, breathe)
	var font := Ink.title_font()
	var fs := int(w * 0.26)
	var at := Vector2(0, c.y + fs * 0.36)
	_art.draw_string(font, at + Vector2(0, 6), "兆", HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(Ink.SHADOW, 0.6))
	_art.draw_string(font, at, "兆", HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color(Ink.VERMILION, 0.9 * breathe + 0.1))
	Ink.draw_enso(_art, c, w * 0.19, Color(Ink.TEXT, 0.16), w * 0.018, 0.6)


## The hint breathes while the screen is up.
func _on_visibility_changed() -> void:
	if _pulse != null:
		_pulse.kill()
		_pulse = null
	if not visible or _hint == null:
		return
	_hint.modulate.a = 1.0
	_pulse = create_tween().set_loops()
	_pulse.tween_property(_hint, "modulate:a", 0.3, 1.0)
	_pulse.tween_property(_hint, "modulate:a", 1.0, 1.0)


func _gui_input(event: InputEvent) -> void:
	if SpellCards.is_tap(event):
		accept_event()
		started.emit()
