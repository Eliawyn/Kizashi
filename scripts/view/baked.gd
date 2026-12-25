extends Node2D
## Peint un visuel une seule fois dans une texture deux fois plus fine que l'écran, puis l'affiche
## réduite : contours lissés même sans anticrénelage matériel, et coût constant par image.

const Painter := preload("res://scripts/view/painters/painter.gd")
## GLES 3 n'impose que 2048 px de côté. Au-delà, un téléphone peut refuser la texture et fermer le jeu.
const MAX_SIDE: float = 2048.0
const MAX_PIXELS: float = 4.0e6
const MIN_SIDE: int = 2

var painter: Painter
var sprite: Sprite2D
var density: float = 0.0

var _viewport: SubViewport


func _init(p_painter: Painter) -> void:
	painter = p_painter
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.add_child(painter)
	add_child(_viewport)
	sprite = Sprite2D.new()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_shader(preload("res://scripts/view/shaders/dissipation.gdshader"))
	add_child(sprite)


## `pixels_per_unit` : pixels physiques pour une unité du visuel.
func bake(pixels_per_unit: float) -> void:
	var size: Vector2 = painter.box.size
	density = pixels_per_unit * 2.0
	density = minf(density, MAX_SIDE / maxf(size.x, size.y))
	density = minf(density, sqrt(MAX_PIXELS / (size.x * size.y)))
	var pixels: Vector2i = Vector2i((size * density).ceil())
	pixels.x = maxi(pixels.x, MIN_SIDE)
	pixels.y = maxi(pixels.y, MIN_SIDE)
	_viewport.size = pixels
	painter.scale = Vector2(density, density)
	painter.position = -painter.box.position * density
	painter.queue_redraw()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	sprite.texture = _viewport.get_texture()
	sprite.position = painter.box.position
	sprite.scale = Vector2(size.x / float(pixels.x), size.y / float(pixels.y))


func set_shader(shader: Shader) -> void:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = shader
	sprite.material = m


## `opacity`, `dissolve`, `flash` ou, pour les flammes, `amount`.
func set_effect(name: StringName, value: float) -> void:
	(sprite.material as ShaderMaterial).set_shader_parameter(name, value)
