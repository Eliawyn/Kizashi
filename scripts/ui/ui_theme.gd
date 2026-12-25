extends RefCounted
## Polices et styles communs. Les polices viennent du système, avec repli sur celle de Godot :
## aucun fichier n'est nécessaire.

const Palette := preload("res://scripts/view/palette.gd")

static var _display: Font
static var _text: Font
static var _chips: Dictionary = {}


static func display_font() -> Font:
	if _display == null:
		_display = _serif(true, 700)
	return _display


static func text_font() -> Font:
	if _text == null:
		_text = _serif(false, 500)
	return _text


static func _serif(italic: bool, weight: int) -> Font:
	# Sur Android, la lecture des polices système dépend du constructeur et peut faire planter le jeu.
	if OS.has_feature("mobile"):
		return ThemeDB.fallback_font
	var font: SystemFont = SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Palatino", "Palatino Linotype", "Noto Serif", "Liberation Serif",
		"Times New Roman", "serif"])
	font.font_italic = italic
	font.font_weight = weight
	font.fallbacks = [ThemeDB.fallback_font]
	return font


static func box(color: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(8)
	return s


static func chip(color: Color) -> StyleBoxFlat:
	if not _chips.has(color):
		_chips[color] = box(color, Palette.PAPER, 1, 6)
	return _chips[color]


static func label(text: String, size: int, display: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", display_font() if display else text_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Palette.INK)
	l.add_theme_constant_override("line_spacing", 0)
	return l
