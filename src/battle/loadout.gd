class_name Loadout
extends Control
## Spell picker shown before a fight, as three quick screens: one single
## target spell, one area spell, one mobility spell. Tap a spell to take
## it and go to the next screen. The picks fill the slots in that order.
## Stands in for the reward screen of milestone 5, so builds can be tried.

signal confirmed(spells: Array[SpellData])

const STEPS := [
	{"role": SpellData.Role.ATTACK, "title": "Single target"},
	{"role": SpellData.Role.AREA, "title": "Area"},
	{"role": SpellData.Role.PLACEMENT, "title": "Mobility"},
]
const BACKGROUND := Color(0.105882, 0.121569, 0.164706, 1.0)
const CARD := Color("#2e3445")
const TEXT := Color("#f4f1e8")
const TEXT_DIM := Color("#8b93a7")
const GUARD := Color("#7ed37b")
const FRAGILE := Color("#ff8a7a")

var pool: Array[SpellData] = []
var picked: Array[SpellData] = []
var step := 0

var _busy := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


## Starts at the first screen. `previous` (last fight's spells) are
## outlined so the same build is one tap per screen.
func open(p_pool: Array[SpellData], previous: Array[SpellData]) -> void:
	pool = p_pool
	picked = previous.duplicate()
	step = 0
	_build()
	show()


func _build() -> void:
	# Remove now, free later: the Back button rebuilding the screen is
	# still inside its own `pressed` signal.
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var back := ColorRect.new()
	back.color = BACKGROUND
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 56)
	margin.add_theme_constant_override("margin_top", 110)
	margin.add_theme_constant_override("margin_bottom", 80)
	add_child(margin)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 28)
	margin.add_child(rows)

	var info: Dictionary = STEPS[step]
	var count := _label("%d / %d" % [step + 1, STEPS.size()], 36, TEXT_DIM)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(count)
	var title := _label(info["title"], 76, TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	rows.add_child(spacer)

	var previous: SpellData = picked[step] if step < picked.size() else null
	for spell in pool:
		if spell.role == info["role"]:
			rows.add_child(_make_card(spell, spell == previous))

	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(filler)
	if step > 0:
		var back_button := Button.new()
		back_button.text = "Back"
		back_button.flat = true
		back_button.custom_minimum_size = Vector2(0, 120)
		back_button.add_theme_font_size_override("font_size", 44)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			back_button.add_theme_color_override(state, TEXT_DIM)
		back_button.pressed.connect(_go_back)
		rows.add_child(back_button)


## Name and cost, what it does, and its passive: three short lines.
func _make_card(spell: SpellData, was_picked: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(_on_card_input.bind(spell, card))
	var box := StyleBoxFlat.new()
	box.bg_color = CARD
	box.set_corner_radius_all(22)
	box.content_margin_left = 40
	box.content_margin_right = 36
	box.content_margin_top = 30
	box.content_margin_bottom = 30
	box.border_width_left = 14
	box.border_color = SpellSlot.accent(spell)
	if was_picked:
		box.set_border_width_all(5)
		box.border_width_left = 14
		box.border_color = TEXT
	card.add_theme_stylebox_override("panel", box)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(body)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(head)
	var name_label := _label(spell.display_name, 50, SpellSlot.accent(spell))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var kind := "Melee" if spell.is_melee() else "Ranged"
	var cost := _label("%d mana · %s" % [spell.mana_cost, kind], 34, TEXT_DIM)
	cost.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(cost)

	body.add_child(_label(spell.description, 38, TEXT))
	var passive_color := FRAGILE if spell.passive_fragility > 0 else GUARD
	body.add_child(_label(spell.passive_description, 34, passive_color))
	return card


func _on_card_input(event: InputEvent, spell: SpellData, card: PanelContainer) -> void:
	var button := event as InputEventMouseButton
	if _busy or button == null or button.button_index != MOUSE_BUTTON_LEFT or button.pressed:
		return
	_busy = true
	# Brief highlight so the tap is felt, then the next screen.
	card.modulate = Color(1.25, 1.25, 1.25)
	await get_tree().create_timer(0.12).timeout
	_busy = false
	while picked.size() <= step:
		picked.append(null)
	picked[step] = spell
	if step + 1 < STEPS.size():
		step += 1
		_build()
		return
	var chosen: Array[SpellData] = []
	for i in STEPS.size():
		chosen.append(picked[i])
	confirmed.emit(chosen)


func _go_back() -> void:
	step = maxi(0, step - 1)
	_build()


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
