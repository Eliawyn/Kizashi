extends "res://scripts/view/painters/painter.gd"
## Bec de braise : théière fêlée armée d'un arc, tournée vers le bas-gauche.

func _init() -> void:
	super()
	box = Rect2(-78, -92, 152, 112)
	head = 84.0


func _draw() -> void:
	shadow(Vector2(6, 3), 45, 15)
	_handle()
	_legs()
	_pot()
	_lid()
	_face()
	_bow()


func _handle() -> void:
	var ring: PackedVector2Array = Ink.arc([34, -52, 50, -62, 63, -52, 60, -34, 48, -20, 36, -16])
	Ink.stroke(self, ring, 10.0, 7.0, LINE)
	Ink.stroke(self, ring, 5.4, 3.0, Color("5b4636"))
	Ink.stroke(self, Ink.arc([42, -56, 52, -58, 59, -50, 57, -38]), 1.6, 0.6, Color("a98a68"))


func _legs() -> void:
	for x: float in [-15.0, 8.0, 30.0]:
		Ink.shape(self, Ink.curve([x - 6, -9, x + 6, -9, x + 7, 1, x + 4, 8, x - 4, 8, x - 7, 1]), Color("4a392d"), LINE, 2.0)


func _pot() -> void:
	var pot: PackedVector2Array = Ink.curve([-10, -56, 9, -59, 29, -55, 43, -40, 45, -22, 35, -6, 10, 1, -14, -4,
		-27, -19, -27, -38])
	Ink.fill(self, pot, Color("e9dcbd"))
	Ink.fill_in(self, pot, Ink.curve([26, -62, 50, -52, 58, -16, 34, 12, -10, 10, -26, -6, 8, -8, 28, -22, 33, -42]), Color("c3ac85"))
	Ink.fill_in(self, pot, Ink.curve([-24, -12, -6, -5, 16, -4, 38, -12, 30, 12, -20, 12]), Color("a78d68"))
	Ink.fill_in(self, pot, Ink.curve([-14, -54, 4, -56, 0, -48, -14, -44, -22, -34]), Color("fbf3dc"))
	# Spirale vermillon.
	var spiral: PackedVector2Array = PackedVector2Array()
	for i: int in range(26):
		var t: float = i / 25.0
		spiral.append(Vector2(26, -24) + Vector2(cos(t * 13.0), sin(t * 13.0) * 0.95) * (1.5 + 10.5 * t))
	Ink.stroke(self, spiral, 2.0, 3.6, Color("b9402a"))
	# Fêlures.
	var crack: Color = Color("4d3a2b")
	Ink.stroke(self, Ink.pts([10, -57, 13, -47, 8, -41, 15, -33, 11, -27]), 2.0, 0.6, crack)
	Ink.stroke(self, Ink.pts([13, -47, 21, -44, 25, -38]), 1.3, 0.4, crack)
	Ink.stroke(self, Ink.pts([-18, -8, -8, -13, -4, -9, 6, -14, 9, -8]), 1.7, 0.5, crack)
	Ink.stroke(self, Ink.pts([-8, -13, -9, -20]), 1.2, 0.4, crack)
	Ink.stroke(self, Ink.pts([40, -30, 34, -37, 35, -43]), 1.2, 0.4, crack)
	Ink.outline(self, pot, 2.8, LINE)


func _lid() -> void:
	var lid: PackedVector2Array = Ink.curve([-15, -56, -8, -66, 9, -70, 27, -65, 34, -55, 20, -51, 9, -50, -4, -51])
	Ink.shape(self, lid, Color("d8c7a2"), LINE, 2.5)
	Ink.stroke(self, Ink.arc([-10, -57, 9, -54, 29, -57]), 1.6, 1.0, Color("8f7650"))
	Ink.stroke(self, Ink.arc([-4, -63, 8, -66, 18, -64]), 1.8, 0.6, Color("f8efd4"))
	Ink.shape(self, Ink.ellipse(Vector2(9, -73), 7.5, 6), Color("6d5440"), LINE, 2.2)
	Ink.stroke(self, Ink.pts([6, -75, 10, -76]), 1.6, 0.8, Color("c4a781"))


func _face() -> void:
	var visor: PackedVector2Array = Ink.curve([-29, -42, -14, -47, 6, -45, 12, -39, 4, -30, -10, -26, -26, -27])
	Ink.shape(self, visor, Color("2a1c18"), LINE, 2.0)
	for eye: Vector2 in [Vector2(-18, -36), Vector2(-3, -37)]:
		Ink.fill(self, Ink.ellipse(eye, 6.2, 4.4, 14), Color("e0672080"))
		Ink.fill(self, Ink.curve([eye.x - 5, eye.y - 2.4, eye.x + 5, eye.y - 0.6, eye.x + 2, eye.y + 2.8, eye.x - 3, eye.y + 2.2]), Color("ff9d2e"))
		Ink.fill(self, Ink.ellipse(eye + Vector2(-0.4, 0.4), 1.8, 1.5, 10), Color("ffec9e"))


func _bow() -> void:
	# Le projectile suit la pente d'une colonne de la grille.
	Ink.stroke(self, Ink.pts([-40, -79, -20, -29, -47, 6]), 1.2, 1.2, Color("2c2a28"))
	Ink.stroke(self, Ink.arc([-39, -81, -53, -64, -58, -38, -57, -14, -46, 8]), 3.2, 3.2, LINE, 3.4)
	Ink.stroke(self, Ink.arc([-40, -79, -53, -62, -57, -38, -55.5, -14, -46.5, 6]), 1.4, 1.4, Color("8a5631"), 2.2)
	for p: Vector2 in [Vector2(-56, -44), Vector2(-57, -32)]:
		Ink.stroke(self, PackedVector2Array([p + Vector2(-3, 0), p + Vector2(4, 1)]), 2.0, 2.0, Color("c2422a"))
	Ink.stroke(self, Ink.pts([-18, -30, -62, -4]), 3.0, 3.0, LINE)
	Ink.stroke(self, Ink.pts([-18, -30, -62, -4]), 1.2, 1.2, Color("c79a5d"))
	Ink.fill(self, Ink.ellipse(Vector2(-66, -2), 9, 8), Color("f28a2a50"))
	Ink.shape(self, Ink.pts([-74, 3, -66, -9, -60, 0]), Color("f7a233"), Color("8e2a14"), 1.6)
	Ink.stroke(self, Ink.arc([-20, -24, -28, -20, -30, -26, -24, -31, -16, -30]), 5.0, 4.4, LINE)
	Ink.stroke(self, Ink.arc([-20, -24, -28, -21, -29, -26, -24, -30, -17, -29]), 2.4, 2.0, Color("6d5440"))
