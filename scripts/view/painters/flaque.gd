extends "res://scripts/view/painters/painter.gd"
## Eau au sol, à plat sur la dalle.

const Art := preload("res://scripts/view/art.gd")

func _init() -> void:
	super()
	set_pigment(0.12, 0.03, 12.0)
	box = Rect2(-50, -30, 100, 60)
	head = 12.0


func _draw() -> void:
	var tex: Texture2D = Art.texture("kizashi_e/terrain_flaque.png")
	if tex != null:
		draw_texture_rect(tex, Art.fitted(tex, Rect2(-44, -22, 88, 44)), false)
		return
	var pool: PackedVector2Array = Ink.curve([-36, 0, -24, -11, -4, -16, 18, -13, 36, -3, 30, 8, 8, 16, -18, 12])
	Ink.shape(self, pool, Color("3d9a94"), Color("0c4a49"), 2.4)
	Ink.fill_in(self, pool, Ink.curve([-28, -2, -10, -11, 14, -9, 24, -2, 0, 2]), Color("7fc9bd"))
	for part: Array in [[-24, 3, -14, 0, -4, 3, 6, 0, 16, 3], [-8, 9, 0, 6, 8, 9, 16, 6], [-10, -6, -2, -8, 6, -6]]:
		Ink.stroke(self, Ink.arc(part), 1.8, 1.0, Color("eef6e4"))
