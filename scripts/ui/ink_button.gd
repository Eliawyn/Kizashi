extends Button
## Bouton tactile : fond uni, carte illustrée ou coup de pinceau. Consomme ses propres événements.

const Palette := preload("res://scripts/view/palette.gd")
const Fonts := preload("res://scripts/ui/ui_theme.gd")
const Icons := preload("res://scripts/view/icons.gd")
const Baked := preload("res://scripts/view/baked.gd")
const Carte := preload("res://scripts/view/painters/carte.gd")

const PLAIN: StringName = &"simple"
const PRIMARY: StringName = &"principal"
const CARD: StringName = &"carte"
const BRUSH: StringName = &"pinceau"

var style: StringName = PLAIN
var caption: String = ""
var icon_kind: StringName = &""
var cost: String = ""
var font_size: int = 16
## Sélection en cours, ou option active dans le menu.
var active: bool = false
## Indisponible mais touchable, pour expliquer pourquoi.
var dimmed: bool = false

var _baked: Baked
var _face: Control
var _pixel_ratio: float = 1.0


static func make(p_caption: String, p_style: StringName, min_size: Vector2, motif: StringName = &"") -> Button:
	var b: Button = load("res://scripts/ui/ink_button.gd").new()
	b.set("caption", p_caption)
	b.set("style", p_style)
	b.custom_minimum_size = min_size
	if motif != &"":
		b.call("_attach_art", motif)
	return b


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_face = Control.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.draw.connect(_draw_face)
	add_child(_face)
	resized.connect(_rebake)
	button_down.connect(_face.queue_redraw)
	button_up.connect(_face.queue_redraw)


func _attach_art(motif: StringName) -> void:
	_baked = Baked.new(Carte.new(motif))
	add_child(_baked)
	move_child(_baked, 0)


func update(p_active: bool, p_dimmed: bool, p_disabled: bool) -> void:
	active = p_active
	dimmed = p_dimmed
	disabled = p_disabled
	refresh()


func refresh() -> void:
	if _baked != null:
		_baked.set_effect(&"opacity", 0.42 if dimmed or disabled else 1.0)
	_face.queue_redraw()


func set_pixel_ratio(ratio: float) -> void:
	_pixel_ratio = ratio
	_rebake()


func _rebake() -> void:
	if _baked != null and size.x > 1.0 and size.y > 1.0:
		(_baked.painter as Carte).fit(size)
		_baked.bake(_pixel_ratio)
	refresh()


func _draw_face() -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	var alpha: float = 0.45 if dimmed or disabled else 1.0
	var pressed_in: bool = button_pressed or get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED
	var color: Color = Palette.INK
	match style:
		PLAIN, PRIMARY:
			var back: Color = Color(Palette.PAPER, 0.88)
			var border: Color = Palette.INK
			if style == PRIMARY:
				back = Palette.WATER
				border = Palette.WATER.darkened(0.35)
				color = Palette.PAPER
			if active:
				back = Palette.INK
				color = Palette.PAPER
			if pressed_in:
				back = back.darkened(0.18)
			_face.draw_style_box(Fonts.box(Color(back, back.a * alpha), Color(border, alpha), 2, 8), rect)
		BRUSH:
			color = Palette.PAPER
		CARD:
			_draw_card(rect, alpha)
			return
	if pressed_in and style == BRUSH:
		_face.draw_style_box(Fonts.box(Color(1, 1, 1, 0.12), Color.TRANSPARENT, 0, 10), rect)
	color = Color(color, alpha)
	if caption == "":
		Icons.draw(_face, icon_kind, rect.get_center(), 10.0, color)
		return
	var fitted: int = _fit(caption, size.x - (22.0 if style == BRUSH else 10.0), font_size)
	var font: Font = Fonts.display_font()
	var width: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x
	var base: float = size.y * 0.5 + (font.get_ascent(fitted) - font.get_descent(fitted)) * 0.5
	_face.draw_string(font, Vector2((size.x - width) * 0.5, base), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted, color)


func _draw_card(rect: Rect2, alpha: float) -> void:
	var font: Font = Fonts.display_font()
	var band: Rect2 = Rect2(4, size.y - 22, size.x - 8, 18)
	_face.draw_style_box(Fonts.box(Color(0.08, 0.1, 0.1, 0.74 * alpha), Color.TRANSPARENT, 0, 4), band)
	var fitted: int = _fit(caption, band.size.x - 4.0, 14)
	var width: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x
	_face.draw_string(font, Vector2((size.x - width) * 0.5, size.y - 8.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted, Color(Palette.PAPER, alpha))
	var cost_width: float = font.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var badge: Rect2 = Rect2(size.x - cost_width - 23.0, 3, cost_width + 20.0, 18)
	_face.draw_style_box(Fonts.box(Color(Palette.PAPER, 0.95 * alpha), Color(Palette.INK, alpha), 1, 6), badge)
	Icons.draw(_face, &"pa", badge.position + Vector2(8, 9), 4.6, Color(Palette.WATER, alpha))
	_face.draw_string(font, badge.position + Vector2(15, 14), cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(Palette.INK, alpha))
	if active:
		_face.draw_style_box(Fonts.box(Color.TRANSPARENT, Palette.GOLD, 4, 8), rect)
		_face.draw_style_box(Fonts.box(Color.TRANSPARENT, Palette.INK, 1, 8), rect.grow(1.0))


static func _fit(text: String, room: float, wanted: int) -> int:
	var s: int = wanted
	while s > 9 and Fonts.display_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > room:
		s -= 1
	return s
