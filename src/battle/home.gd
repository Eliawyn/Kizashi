class_name Home
extends Control
## Title screen: the game's name and "Tap to start". A tap anywhere
## starts a new run.

signal started

var _hint: Label
var _pulse: Tween


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var rows := SpellCards.screen(self)
	var top := Control.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(top)
	var title := SpellCards.label("Kizashi", 140, SpellCards.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title)
	var sub := SpellCards.label("4 fights. Win them all.", 40, SpellCards.TEXT_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(sub)
	var bottom := Control.new()
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(bottom)
	_hint = SpellCards.label("Tap to start", 56, Color("#f2c14e"))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_hint)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 160)
	rows.add_child(gap)
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


## The hint breathes while the screen is up.
func _on_visibility_changed() -> void:
	if _pulse != null:
		_pulse.kill()
		_pulse = null
	if not visible or _hint == null:
		return
	_hint.modulate.a = 1.0
	_pulse = create_tween().set_loops()
	_pulse.tween_property(_hint, "modulate:a", 0.35, 0.8)
	_pulse.tween_property(_hint, "modulate:a", 1.0, 0.8)


func _gui_input(event: InputEvent) -> void:
	if SpellCards.is_tap(event):
		accept_event()
		started.emit()
