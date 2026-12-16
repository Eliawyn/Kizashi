class_name Loadout
extends Control
## Spell picker shown before a fight: tap spells to equip three of them
## (the order you pick them in is the slot order), then Fight.
## Stands in for the reward screen of milestone 5, so builds can be tried.

signal confirmed(spells: Array[SpellData])

const SLOTS := 3
const BACKGROUND := Color(0.105882, 0.121569, 0.164706, 0.98)
const CARD := Color("#2e3445")
const TEXT := Color("#f4f1e8")
const TEXT_DIM := Color("#a7aec0")
const ARMOR := Color("#7ed37b")
const FRAGILE := Color("#ff8a7a")
const BUTTON := Color(0.94902, 0.756863, 0.305882, 1)
const BUTTON_OFF := Color(0.231373, 0.258824, 0.329412, 1)

var pool: Array[SpellData] = []
var picked: Array[SpellData] = []

var _cards: Array[PanelContainer] = []
var _heads: Array[Label] = []
var _head_texts: Array[String] = []
var _fight: Button
var _hint: Label
var _press_at := Vector2.ZERO


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


## Builds the list for `p_pool`, with `p_picked` already equipped.
func open(p_pool: Array[SpellData], p_picked: Array[SpellData]) -> void:
	pool = p_pool
	picked = p_picked.duplicate()
	for child in get_children():
		child.free()
	_cards.clear()
	_heads.clear()
	_head_texts.clear()

	var back := ColorRect.new()
	back.color = BACKGROUND
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 24)
	margin.add_child(rows)

	var title := _label("Choose 3 spells", 60, TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title)
	_hint = _label("", 34, TEXT_DIM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 18)
	scroll.add_child(list)
	for spell in pool:
		var card := _make_card(spell)
		list.add_child(card)
		_cards.append(card)

	_fight = Button.new()
	_fight.custom_minimum_size = Vector2(0, 150)
	_fight.add_theme_font_size_override("font_size", 56)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_fight.add_theme_color_override(state, BACKGROUND)
	_fight.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.65))
	for state in ["normal", "hover", "focus", "pressed"]:
		_fight.add_theme_stylebox_override(state, _box(BUTTON, 24))
	_fight.add_theme_stylebox_override("disabled", _box(BUTTON_OFF, 24))
	_fight.pressed.connect(func() -> void: confirmed.emit(picked.duplicate()))
	rows.add_child(_fight)
	_refresh()
	show()


func _make_card(spell: SpellData) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.gui_input.connect(_on_card_input.bind(spell))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(body)
	var accent := SpellSlot.accent(spell)
	var kind := "Melee" if spell.is_melee() else "Ranged"
	var element := String(spell.element).capitalize() if spell.element != &"" else "No element"
	var head := _label("%s   ·   %s %s" % [spell.display_name, element, kind.to_lower()], 42, accent)
	body.add_child(head)
	_heads.append(head)
	_head_texts.append(head.text)
	var stats := "%d mana · range %s" % [spell.mana_cost, spell.range_text().substr(1)]
	if spell.cooldown > 0:
		stats += " · cooldown %d" % spell.cooldown
	if spell.available_from_turn > 1:
		stats += " · from turn %d" % spell.available_from_turn
	body.add_child(_label(stats, 32, TEXT_DIM))
	body.add_child(_label(spell.description, 32, TEXT))
	var passive_color := FRAGILE if spell.passive_fragility > 0 else ARMOR
	body.add_child(_label("Passive · %s: %s" % [spell.passive_name, spell.passive_description], 32, passive_color))
	return card


func _on_card_input(event: InputEvent, spell: SpellData) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_press_at = button.global_position
		return
	# A finger that moved was scrolling the list, not choosing.
	if button.global_position.distance_to(_press_at) > 30.0:
		return
	if picked.has(spell):
		picked.erase(spell)
	elif picked.size() < SLOTS:
		picked.append(spell)
	_refresh()


func _refresh() -> void:
	for i in _cards.size():
		var spell := pool[i]
		var slot := picked.find(spell)
		var box := _box(CARD if slot < 0 else CARD.lightened(0.12), 18)
		box.set_content_margin_all(24)
		box.border_width_left = 12
		box.border_color = SpellSlot.accent(spell)
		if slot >= 0:
			box.set_border_width_all(6)
			box.border_width_left = 12
			box.border_color = TEXT
		_cards[i].add_theme_stylebox_override("panel", box)
		_heads[i].text = _head_texts[i] + ("   ·   slot %d" % (slot + 1) if slot >= 0 else "")
	_fight.disabled = picked.size() != SLOTS
	_fight.text = "Fight" if picked.size() == SLOTS else "Pick %d more" % (SLOTS - picked.size())
	_hint.text = "Melee spells guard you, ranged ones make you fragile.\nTap to equip or remove."


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box
