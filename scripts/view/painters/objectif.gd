extends "res://scripts/view/painters/painter.gd"
## Objectif de mission : lanterne de pierre. Réservé aux cartes futures.

func _draw() -> void:
	shadow(Vector2(0, 3), 34, 12)
	Ink.shape(self, Ink.pts([-16, 6, -12, -30, 12, -30, 16, 6]), Color("8b8d80"), LINE, 2.4)
	Ink.shape(self, Ink.pts([-20, -30, -18, -54, 18, -54, 20, -30]), Color("a9a793"), LINE, 2.4)
	Ink.fill(self, Ink.ellipse(Vector2(0, -42), 8, 8), Color("ffc65a"))
	Ink.shape(self, Ink.curve([-32, -54, 0, -80, 32, -54, 0, -50]), Color("6b6f66"), LINE, 2.4)
