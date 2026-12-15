class_name SpellCursor
extends Control
## Feedback while aiming a spell, drawn over the whole screen:
## - a chip pinned just above the finger, in the spell's colour, so you
##   feel you are holding the spell;
## - a card in the top bar with the spell's name and what it will do on the
##   tile under the finger, or why it cannot be cast there.
## Neither covers the grid around the aimed tile, so the previews on the
## tiles and units stay visible.

const BACKGROUND := Color(0.09, 0.1, 0.14, 1.0)
const TEXT := Color("#f4f1e8")
const OK := Color("#7ed37b")
const NOPE := Color("#ff7a6b")

var spell: SpellData
var detail := ""
var valid := false
var finger := Vector2.ZERO
## Chip radius in pixels.
var chip_radius := 40.0
## Where the card goes (the top bar, in canvas coordinates).
var card_rect := Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	hide()


func point_at(point: Vector2, p_spell: SpellData, p_detail: String, p_valid: bool) -> void:
	spell = p_spell
	detail = p_detail
	valid = p_valid
	finger = point
	position = Vector2.ZERO
	size = get_viewport_rect().size
	show()
	queue_redraw()


func _draw() -> void:
	if spell == null:
		return
	var accent: Color = SpellSlot.ROLE_COLORS.get(spell.role, TEXT)
	var font := get_theme_default_font()
	_draw_card(font, accent)
	_draw_chip(font, accent)


func _draw_card(font: Font, accent: Color) -> void:
	var rect := card_rect
	var box := StyleBoxFlat.new()
	box.bg_color = BACKGROUND
	box.set_corner_radius_all(int(rect.size.y * 0.3))
	box.set_border_width_all(int(maxf(3.0, rect.size.y * 0.05)))
	box.border_color = accent if valid else NOPE
	draw_style_box(box, rect)
	var font_size := int(rect.size.y * 0.42)
	var baseline := rect.position.y + rect.size.y * 0.5 + font_size * 0.36
	var text := "%s   ·   %s" % [spell.display_name, detail]
	var name_width := font.get_string_size(spell.display_name + "   ·   ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var total := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := rect.position.x + (rect.size.x - total) / 2.0
	draw_string(font, Vector2(x, baseline), spell.display_name + "   ·   ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, accent)
	draw_string(font, Vector2(x + name_width, baseline), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, OK if valid else NOPE)


## A coloured disc with the spell's initial, lifted above the fingertip.
func _draw_chip(font: Font, accent: Color) -> void:
	var center := finger + Vector2(0, -chip_radius * 1.9)
	var color := accent if valid else accent.darkened(0.5)
	draw_circle(center + Vector2(0, chip_radius * 0.12), chip_radius, Color(0, 0, 0, 0.35))
	draw_circle(center, chip_radius, color)
	draw_arc(center, chip_radius, 0.0, TAU, 40, TEXT if valid else NOPE, maxf(3.0, chip_radius * 0.12), true)
	var font_size := int(chip_radius * 1.1)
	draw_string(font, center + Vector2(-chip_radius, font_size * 0.36), spell.display_name.left(1), HORIZONTAL_ALIGNMENT_CENTER, chip_radius * 2.0, font_size, BACKGROUND)
