class_name SpellCards
extends RefCounted
## Builds the spell cards and labels shared by the spell picker and the
## reward screen: name and cost, what it does, and its passive, in three
## short lines. The caller connects the card's `gui_input` for taps.

const BACKGROUND := Color(0.105882, 0.121569, 0.164706, 1.0)
const CARD := Color("#2e3445")
const TEXT := Color("#f4f1e8")
const TEXT_DIM := Color("#8b93a7")
const GUARD := Color("#7ed37b")
const FRAGILE := Color("#ff8a7a")


## `outlined` draws a light border (the current pick). `tag`, when set,
## is a small word before the name (e.g. "New").
static func make(spell: SpellData, outlined := false, tag := "") -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := StyleBoxFlat.new()
	box.bg_color = CARD
	box.set_corner_radius_all(22)
	box.content_margin_left = 40
	box.content_margin_right = 36
	box.content_margin_top = 26
	box.content_margin_bottom = 26
	box.border_width_left = 14
	box.border_color = SpellSlot.accent(spell)
	if outlined:
		box.set_border_width_all(5)
		box.border_width_left = 14
		box.border_color = TEXT
	card.add_theme_stylebox_override("panel", box)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(body)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(head)
	if tag != "":
		var tag_label := label(tag + "  ", 34, GUARD)
		tag_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		head.add_child(tag_label)
	var name_label := label(spell.display_name, 48, SpellSlot.accent(spell))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var kind := "Melee" if spell.is_melee() else "Ranged"
	var cost := label("%d mana · %s %s" % [spell.mana_cost, kind, spell.range_text()], 32, TEXT_DIM)
	cost.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(cost)

	body.add_child(label(spell.description, 36, TEXT))
	if spell.passive_description != "":
		var passive_color := FRAGILE if spell.passive_fragility > 0 else GUARD
		body.add_child(label(spell.passive_description, 32, passive_color))
	return card


static func label(text: String, font_size: int, color: Color) -> Label:
	var result := Label.new()
	result.text = text
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


## Full-width flat text button (Back, Skip).
static func flat_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.flat = true
	button.custom_minimum_size = Vector2(0, 120)
	button.add_theme_font_size_override("font_size", 44)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, TEXT_DIM)
	return button


## Dark full-screen background plus a margin and a column to fill.
static func screen(parent: Control) -> VBoxContainer:
	var back := ColorRect.new()
	back.color = BACKGROUND
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(back)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 56)
	margin.add_theme_constant_override("margin_top", 110)
	margin.add_theme_constant_override("margin_bottom", 80)
	parent.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 28)
	margin.add_child(rows)
	return rows


static func is_tap(event: InputEvent) -> bool:
	var button := event as InputEventMouseButton
	return button != null and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed
