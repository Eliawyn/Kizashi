extends Control
## Bandeau du haut : tour et camp actif, PV chiffrés, PA en losanges.

const Palette := preload("res://scripts/view/palette.gd")
const Fonts := preload("res://scripts/ui/ui_theme.gd")
const Icons := preload("res://scripts/view/icons.gd")

var enemy_turn: bool = false
var turn: int = 1
var hp: int = 18
var hp_max: int = 18
var ap: int = 3
var ap_max: int = 3
var spend: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, 34)


## Taille de texte et abscisses : le texte rétrécit tant que camp, PV et PA ne tiennent pas côte à côte.
func measure() -> Dictionary:
	var gems: float = ap_max * 14.0
	var font_size: int = 17
	while true:
		var ap_x: float = size.x - gems - 10.0 - _width("%d PA" % ap, font_size)
		var hp_width: float = _width("%d PV" % hp, font_size) + 20.0
		var left: float = 46.0 + _width("Tour ennemi · %d" % turn, font_size)
		if font_size <= 11 or left + hp_width + 14.0 <= ap_x:
			return {"font_size": font_size, "hp_x": maxf(left, (left + ap_x - hp_width) * 0.5), "hp_width": hp_width, "ap_x": ap_x}
		font_size -= 1
	return {}


func _width(text: String, font_size: int) -> float:
	return Fonts.display_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _draw() -> void:
	var font: Font = Fonts.display_font()
	var middle: float = size.y * 0.5
	var camp: Color = Palette.RED if enemy_turn else Palette.WATER
	var fit: Dictionary = measure()
	var text_size: int = fit["font_size"]
	draw_style_box(Fonts.box(Color(Palette.PAPER_DARK, 0.9), Color(Palette.INK, 0.35), 1, 9), Rect2(Vector2.ZERO, size))
	draw_style_box(Fonts.box(camp, Color.TRANSPARENT, 0, 9), Rect2(0, 0, 32, size.y))
	Icons.draw(self, &"ennemi" if enemy_turn else &"heroine", Vector2(16, middle), 9.0, Palette.PAPER)
	draw_string(font, Vector2(40, middle + 6), "%s · %d" % ["Tour ennemi" if enemy_turn else "Ton tour", turn], HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, Palette.INK)
	draw_string(font, Vector2(fit["ap_x"], middle + 6), "%d PA" % ap, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, Palette.INK)
	for i: int in range(ap_max):
		var at: Vector2 = Vector2(size.x - ap_max * 14.0 - 1.0 + i * 14.0, middle)
		Icons.draw(self, &"pa", at, 6.6, Palette.INK)
		if i < ap - spend:
			Icons.draw(self, &"pa", at, 5.0, Color("2c9a88"))
		elif i < ap:
			# PA que l'aperçu dépenserait.
			Icons.draw(self, &"pa", at, 5.0, Palette.GOLD)
		else:
			Icons.draw(self, &"pa", at, 5.0, Palette.PAPER_DARK)
	var hp_x: float = fit["hp_x"]
	Icons.draw(self, &"pv", Vector2(hp_x + 7, middle), 7.5, Palette.RED)
	draw_string(font, Vector2(hp_x + 19, middle + 6), "%d PV" % hp, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, Palette.INK)
