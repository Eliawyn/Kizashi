extends Control
## Page plein écran : fond papier, colonne centrée, boutons d'au moins 44 unités.

const InkButton := preload("res://scripts/ui/ink_button.gd")
const Fonts := preload("res://scripts/ui/ui_theme.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Art := preload("res://scripts/view/art.gd")

var column: VBoxContainer
var scroll: ScrollContainer

var _margin: MarginContainer
var _veil: ColorRect
var _backdrop: TextureRect
var _wash: ColorRect
var _ornaments: Control
var _sun: TextureRect
var _maple_left: TextureRect
var _maple_right: TextureRect
var _mountains: TextureRect
var _pine: TextureRect


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_veil = ColorRect.new()
	_veil.color = Palette.PAPER
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_veil)
	_backdrop = TextureRect.new()
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.hide()
	add_child(_backdrop)
	_ornaments = Control.new()
	_ornaments.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ornaments.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_ornaments)
	_mountains = Art.picture("shared/mountains.png")
	_sun = Art.picture("shared/sun.png")
	_maple_left = Art.picture("shared/maple.png")
	_maple_right = Art.picture("shared/maple.png")
	_maple_right.flip_h = true
	_pine = Art.picture("shared/pine.png")
	for piece: TextureRect in [_mountains, _sun, _maple_left, _maple_right, _pine]:
		piece.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_ornaments.add_child(piece)
	_ornaments.hide()
	_wash = ColorRect.new()
	_wash.color = Color(Palette.PAPER, 0.62)
	_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wash.hide()
	add_child(_wash)
	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_margin)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_margin.add_child(scroll)
	column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	scroll.add_child(column)


func arrange(area: Vector2, insets: Vector4) -> void:
	var side: float = maxf(16.0, (area.x - 520.0) * 0.5)
	_margin.add_theme_constant_override("margin_left", int(side + insets.x))
	_margin.add_theme_constant_override("margin_right", int(side + insets.z))
	_margin.add_theme_constant_override("margin_top", int(18.0 + insets.y))
	_margin.add_theme_constant_override("margin_bottom", int(12.0 + insets.w))
	_layout_ornaments(area)


func dress(kind: StringName) -> void:
	var backdrop_id: String = ""
	match kind:
		&"home":
			backdrop_id = "home/valley.png"
		&"map":
			backdrop_id = "map/landscape.png"
	_backdrop.texture = Art.texture(backdrop_id) if backdrop_id != "" else null
	_backdrop.visible = _backdrop.texture != null
	if kind == &"home" or kind == &"map":
		_ornaments.hide()
		_wash.visible = _backdrop.visible
		_wash.color = Color(Palette.PAPER, 0.42 if kind == &"home" else 0.38)
	else:
		_ornaments.visible = Art.exists("shared/mountains.png") or Art.exists("shared/sun.png")
		_wash.visible = _ornaments.visible
		_wash.color = Color(Palette.PAPER, 0.80)
		_maple_left.modulate = Color(1, 1, 1, 0.34)
		_maple_right.modulate = Color(1, 1, 1, 0.34)
		_pine.modulate = Color(1, 1, 1, 0.30)
		_mountains.modulate = Color(1, 1, 1, 0.62)


func picture(id: String, height: float) -> TextureRect:
	var rect: TextureRect = Art.picture(id, height)
	column.add_child(rect)
	return rect


func clear() -> void:
	for child: Node in column.get_children():
		child.queue_free()


func title(text: String) -> void:
	var label: Label = Fonts.label(text, 28, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)


func note(text: String) -> void:
	var label: Label = Fonts.label(text, 15)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)


func button(caption: String, primary: bool = false) -> Button:
	var b: Button = InkButton.make(caption, InkButton.PRIMARY if primary else InkButton.PLAIN, Vector2(0, 48))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(b)
	return b


func _layout_ornaments(area: Vector2) -> void:
	if area.x < 2.0 or area.y < 2.0:
		return
	_mountains.position = Vector2(-area.x * 0.04, area.y * 0.10)
	_mountains.size = Vector2(area.x * 1.08, area.x * 0.62)
	_sun.position = Vector2(area.x * 0.86, 4.0)
	_sun.size = Vector2(area.x * 0.12, area.x * 0.12)
	_maple_left.position = Vector2(-area.x * 0.46, -area.y * 0.08)
	_maple_left.size = Vector2(area.x * 0.36, area.x * 0.36)
	_maple_right.position = Vector2(area.x * 0.84, area.y * 0.84)
	_maple_right.size = Vector2(area.x * 0.30, area.x * 0.30)
	_pine.position = Vector2(-area.x * 0.28, area.y * 0.28)
	_pine.size = Vector2(area.x * 0.14, area.x * 0.14)
