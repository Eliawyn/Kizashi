extends "res://scripts/view/painters/painter.gd"
## Feu au sol.

func _init() -> void:
	super()
	set_pigment(0.12, 0.04, 9.0)
	box = Rect2(-46, -78, 92, 100)
	head = 60.0


func _draw() -> void:
	for i: int in range(5):
		Ink.fill(self, Ink.ellipse(Vector2(0, 2), 44 - i * 6, 18 - i * 2.4), Color(0.96, 0.5, 0.14, 0.12))
	for x: float in [-13.0, -4.0, 6.0, 14.0]:
		Ink.fill(self, Ink.ellipse(Vector2(x, 5 + absf(x) * -0.12), 8, 4.4, 12), Color("2b211d"))
	var outer: PackedVector2Array = Ink.curve([0, 9, -17, 6, -25, -8, -20, -24, -13, -33, -14, -22, -7, -30, -8, -48,
		2, -68, 3, -50, 12, -40, 13, -28, 19, -38, 24, -20, 24, -5, 15, 7], 5)
	Ink.shape(self, outer, Color("dd4d1c"), Color("7d2415"), 2.2)
	Ink.fill(self, Ink.curve([0, 8, -13, 4, -18, -9, -13, -20, -8, -14, -3, -30, 1, -47, 5, -32, 10, -20, 14, -24, 18, -10,
		12, 5], 5), Color("f58a26"))
	Ink.fill(self, Ink.curve([0, 7, -8, 2, -10, -8, -4, -14, 0, -28, 4, -14, 9, -9, 7, 3], 5), Color("ffc94a"))
	Ink.fill(self, Ink.curve([0, 6, -4, 1, -3, -6, 0, -13, 4, -5, 4, 2], 5), Color("fff0b0"))
	for spark: Vector2 in [Vector2(-19, -45), Vector2(15, -55), Vector2(-9, -66), Vector2(24, -42)]:
		Ink.fill(self, Ink.ellipse(spark, 1.8, 2.6, 8), Color("f0772a"))
