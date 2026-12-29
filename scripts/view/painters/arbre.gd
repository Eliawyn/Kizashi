extends "res://scripts/view/painters/painter.gd"
## Arbre du jalon E, ancré au pied du tronc. Visuel abîmé à 6 PV ou moins.

const Art := preload("res://scripts/view/art.gd")

var hurt: bool = false


func _init() -> void:
	super()
	set_pigment(0.08, 0.05, 16.0)
	box = Rect2(-48, -96, 96, 112)
	head = 88.0


func setup_hurt(value: bool) -> void:
	hurt = value


func _draw() -> void:
	var id: String = "kizashi_e/terrain_arbre_abime.png" if hurt else "kizashi_e/terrain_arbre.png"
	var tex: Texture2D = Art.texture(id)
	if tex == null:
		shadow(Vector2(0, 4), 22, 8)
		Ink.fill(self, Ink.ellipse(Vector2(0, -28), 22, 26), Color("3d6a32"))
		return
	var fitted: Rect2 = Art.fitted(tex, Rect2(-40, -92, 80, 100))
	draw_texture_rect(tex, fitted, false)
