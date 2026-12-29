extends "res://scripts/view/painters/painter.gd"
## Rideau de vapeur : volutes claires cernées d'eau, lisibles sans la couleur.

const Art := preload("res://scripts/view/art.gd")

func _init() -> void:
	super()
	set_pigment(0.06, 0.03, 16.0)
	box = Rect2(-56, -82, 112, 104)
	head = 66.0


func _draw() -> void:
	var tex: Texture2D = Art.texture("kizashi_e/terrain_vapeur.png")
	if tex != null:
		draw_texture_rect(tex, Art.fitted(tex, Rect2(-48, -78, 96, 90)), false)
		return
	Ink.fill(self, Ink.ellipse(Vector2(0, 3), 46, 19), Color("10686430"))
	var puffs: Array = [[-24, -10, 21, 15], [24, -9, 22, 15], [0, -4, 27, 16], [-14, -32, 20, 17], [15, -33, 21, 18],
		[0, -49, 18, 15]]
	for p: Array in puffs:
		Ink.fill(self, Ink.ellipse(Vector2(p[0], p[1]), p[2] + 2.6, p[3] + 2.6), Color("2d7d76"))
	for p: Array in puffs:
		Ink.fill(self, Ink.ellipse(Vector2(p[0], p[1]), p[2], p[3]), Color("dff0e2"))
		Ink.fill(self, Ink.ellipse(Vector2(p[0] - 3, p[1] - 4), p[2] * 0.66, p[3] * 0.58), Color("f8fbee"))
	for curl: Array in [[-24, -8, 1.0], [20, -10, -1.0], [2, -34, 1.0]]:
		var line: PackedVector2Array = PackedVector2Array()
		for i: int in range(17):
			var t: float = i / 16.0
			line.append(Vector2(curl[0], curl[1]) + Vector2(cos(t * 7.6) * curl[2], sin(t * 7.6) * 0.8) * (2.0 + 9.0 * t))
		Ink.stroke(self, line, 1.4, 2.4, Color("3f918a"))
	for side: float in [-1.0, 1.0]:
		Ink.stroke(self, Ink.arc([side * 12, -60, side * 18, -67, side * 11, -72, side * 16, -79]), 2.6, 0.7, Color("3f918a"))
