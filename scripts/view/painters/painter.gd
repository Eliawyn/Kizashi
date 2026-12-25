extends Node2D
## Base des visuels peints. Origine : contact des pieds avec la dalle. Unités : repère 844 × 650.
## Pour remplacer un visuel, fournir une autre classe avec les mêmes trois éléments : `box` (zone
## peinte), `head` (hauteur d'ancrage des étiquettes) et `_draw`.

const Ink := preload("res://scripts/view/ink.gd")
const Palette := preload("res://scripts/view/palette.gd")
const PIGMENT: Shader = preload("res://scripts/view/shaders/pigment.gdshader")

const LINE: Color = Color("1b2526")

var box: Rect2 = Rect2(-60, -100, 120, 125)
var head: float = 80.0


func _init() -> void:
	set_pigment(0.2, 0.07, 14.0)


func set_pigment(pigment: float, grain: float, cell: float) -> void:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = PIGMENT
	m.set_shader_parameter("pigment", pigment)
	m.set_shader_parameter("grain", grain)
	m.set_shader_parameter("cell", cell)
	material = m


func shadow(center: Vector2, rx: float, ry: float) -> void:
	for i: int in range(4):
		var k: float = 1.0 - i * 0.17
		Ink.fill(self, Ink.ellipse(center, rx * k, ry * k), Color(0.13, 0.1, 0.08, 0.13))
