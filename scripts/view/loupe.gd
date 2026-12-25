extends Control
## Agrandissement au-dessus du doigt pendant un appui maintenu. Montre le même monde 2D à travers
## une seconde vue ; ne participe ni au ciblage ni à la simulation.

const Fonts := preload("res://scripts/ui/ui_theme.gd")
const Palette := preload("res://scripts/view/palette.gd")

const RADIUS: float = 66.0
const ZOOM: float = 2.0

var _viewport: SubViewport
var _view: TextureRect
var _name: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewport = SubViewport.new()
	_viewport.disable_3d = true
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_view = TextureRect.new()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.size = Vector2(RADIUS, RADIUS) * 2.0
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = preload("res://scripts/view/shaders/loupe.gdshader")
	_view.material = m
	add_child(_view)
	_name = Fonts.label("", 15, true)
	_name.add_theme_stylebox_override("normal", Fonts.chip(Palette.INK))
	_name.add_theme_color_override("font_color", Palette.PAPER)
	add_child(_name)
	hide()


func _ready() -> void:
	_viewport.world_2d = get_tree().root.world_2d


func open(finger: Vector2, caption: String, pixel_ratio: float, top_limit: float) -> void:
	var side: float = RADIUS * 2.0
	_viewport.size = Vector2i(Vector2(side, side) * pixel_ratio)
	var k: float = ZOOM * pixel_ratio
	_viewport.canvas_transform = Transform2D(0.0, Vector2(k, k), 0.0, Vector2(side, side) * 0.5 * pixel_ratio - finger * k)
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_view.texture = _viewport.get_texture()
	var at: Vector2 = finger - Vector2(RADIUS, side + 44.0)
	at.x = clampf(at.x, 4.0, maxf(4.0, size.x - side - 4.0))
	at.y = maxf(at.y, top_limit)
	_view.position = at
	_name.text = caption
	_name.visible = caption != ""
	_name.reset_size()
	_name.position = at + Vector2(RADIUS - _name.size.x * 0.5, side - 16.0)
	show()


func close() -> void:
	hide()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func disc() -> Rect2:
	return _view.get_global_rect()
