class_name SpellCards
extends RefCounted
## Builds the spell cards and labels shared by the spell picker and the
## reward screen: name and cost, what it does, and its passive, in three
## short lines. The caller connects the card's `gui_input` for taps.

const BACKGROUND := Ink.BG
const CARD := Ink.PANEL_HIGH
const TEXT := Ink.TEXT
const TEXT_DIM := Ink.TEXT_DIM
const GUARD := Ink.GOOD
const FRAGILE := Ink.VERMILION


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


## A spell offered as a real card: the small card art on top (seal,
## name, cost, range), then what it does and its passive in a few words
## underneath. The caller connects `gui_input` for taps.
static func tall(spell: SpellData, tag := "") -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_STOP
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 14)
	if tag != "":
		var tag_label := label(tag, 32, Ink.GOLD)
		tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(tag_label)
	var art := Control.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.custom_minimum_size = Vector2(0, 440)
	art.draw.connect(func() -> void:
		var h := art.size.y
		var w := minf(art.size.x * 0.9, h * 0.72)
		Ink.draw_card(art, Rect2(Vector2((art.size.x - w) / 2.0, 0), Vector2(w, h * 0.97)), spell, art.get_theme_default_font()))
	column.add_child(art)
	var kind := "Melee" if spell.is_melee() else "Ranged"
	var what := label("%s\n%s" % [kind, spell.description], 28, TEXT)
	what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(what)
	if spell.passive_description != "":
		var passive := label(spell.passive_description, 26, FRAGILE if spell.passive_fragility > 0 else GUARD)
		passive.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(passive)
	return column


## A label in the serif title font.
static func title(text: String, font_size: int, color: Color) -> Label:
	var result := label(text, font_size, color)
	result.add_theme_font_override("font", Ink.title_font())
	return result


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
	var back := Night.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.show_torii = false
	back.horizon = 1500.0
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
