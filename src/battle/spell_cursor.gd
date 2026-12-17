class_name SpellCursor
extends Control
## Feedback while aiming a spell, drawn over the whole screen:
## - a chip pinned just above the finger, in the spell's colour, so you
##   feel you are holding the spell;
## - a card in the top bar with the spell's name and what it will do on the
##   tile under the finger, or why it cannot be cast there.
## Neither covers the grid around the aimed tile, so the previews on the
## tiles and units stay visible.

const BACKGROUND := Ink.PANEL
const TEXT := Ink.TEXT
const OK := Ink.GOOD
const NOPE := Ink.VERMILION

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


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if spell == null:
		return
	var accent: Color = SpellSlot.accent(spell)
	var font := get_theme_default_font()
	_draw_card(font, accent)
	_draw_chip(font, accent)


func _draw_card(font: Font, accent: Color) -> void:
	var rect := card_rect
	var box := StyleBoxFlat.new()
	box.bg_color = BACKGROUND
	box.set_corner_radius_all(int(rect.size.y * 0.3))
	box.set_border_width_all(int(maxf(3.0, rect.size.y * 0.05)))
	box.border_color = Ink.GOLD if valid else NOPE
	box.shadow_color = Color(Ink.SHADOW, 0.5)
	box.shadow_size = 6
	draw_style_box(box, rect)
	var font_size := int(rect.size.y * 0.42)
	var baseline := rect.position.y + rect.size.y * 0.5 + font_size * 0.36
	var text := "%s   ·   %s" % [spell.display_name, detail]
	var name_width := font.get_string_size(spell.display_name + "   ·   ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var total := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := rect.position.x + (rect.size.x - total) / 2.0
	draw_string(font, Vector2(x, baseline), spell.display_name + "   ·   ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Ink.TEXT)
	draw_string(font, Vector2(x + name_width, baseline), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, OK if valid else NOPE)


## The spell's seal, held just above the fingertip, tilting with a
## little sway; faded when it can't be cast here.
func _draw_chip(_font: Font, _accent: Color) -> void:
	var center := finger + Vector2(0, -chip_radius * 1.9)
	var side := chip_radius * 2.0
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Ink.SHADOW, 0.5)
	box.set_corner_radius_all(int(side * 0.16))
	draw_style_box(box, Rect2(center - Vector2(side, side) / 2.0 + Vector2(side * 0.06, side * 0.1), Vector2(side, side)))
	var tilt := -0.08 + sin(Time.get_ticks_msec() * 0.006) * 0.04
	Ink.draw_seal(self, center, side, spell, 1.0 if valid else 0.45, tilt)
