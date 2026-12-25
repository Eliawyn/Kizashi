extends "res://scripts/view/painters/painter.gd"
## Héroïne : chapeau conique ocre, cape bleu pétrole, écharpe rouge, bâton.

func _init() -> void:
	super()
	box = Rect2(-82, -112, 142, 134)
	head = 105.0


func _draw() -> void:
	shadow(Vector2(-4, 3), 44, 15)
	_scarf()
	_legs()
	_staff()
	_body()
	_cape()
	_head()
	_hat()


func _scarf() -> void:
	var upper: PackedVector2Array = Ink.curve([-4, -50, -20, -56, -34, -66, -50, -64, -76, -76, -66, -62,
		-72, -56, -52, -54, -38, -54, -22, -44, -6, -42])
	var lower: PackedVector2Array = Ink.curve([-6, -46, -22, -46, -36, -48, -52, -42, -70, -46, -62, -38,
		-66, -28, -50, -32, -36, -36, -20, -36, -6, -38])
	Ink.shape(self, lower, Color("8e2a18"), LINE, 2.0)
	Ink.shape(self, upper, Color("c2422a"), LINE, 2.0)
	Ink.stroke(self, Ink.arc([-14, -48, -32, -58, -50, -59, -66, -68]), 1.6, 0.4, Color("7d2415"))
	Ink.stroke(self, Ink.arc([-20, -52, -36, -62, -52, -60]), 1.4, 0.4, Color("ea7a55"))


func _legs() -> void:
	for x: float in [-9.0, 9.0]:
		Ink.shape(self, Ink.curve([x - 7, -14, x + 7, -14, x + 8, -2, x + 12, 4, x + 4, 8, x - 7, 6]),
			Color("2b2723"), LINE, 2.0)
		Ink.stroke(self, Ink.pts([x - 5, -4, x + 6, -4]), 1.4, 1.0, Color("6b5a45"))


func _staff() -> void:
	Ink.stroke(self, Ink.arc([27, 10, 32, -22, 37, -52, 45, -82]), 5.6, 4.6, LINE)
	Ink.stroke(self, Ink.arc([27, 9, 32, -22, 37, -52, 44.6, -80]), 3.0, 2.2, Color("8a5c33"))
	Ink.stroke(self, Ink.pts([39, -62, 44, -61]), 2.6, 2.6, Color("af3b20"))


func _body() -> void:
	var torso: PackedVector2Array = Ink.curve([-6, -46, 12, -47, 22, -38, 24, -22, 21, -7, 6, -4, -8, -8])
	Ink.shape(self, torso, Color("3a332d"), LINE, 2.2)
	Ink.stroke(self, Ink.arc([4, -40, 12, -28, 14, -8]), 1.6, 0.8, Color("77664f"))
	Ink.stroke(self, Ink.pts([2, -21, 24, -21]), 4.0, 3.6, Color("7a4a2a"))
	Ink.shape(self, Ink.curve([17, -40, 27, -36, 37, -33, 38, -26, 28, -26, 18, -29]), Color("453b32"), LINE, 2.0)
	Ink.shape(self, Ink.ellipse(Vector2(36.5, -30), 4.6, 4.4, 12), Color("c9986a"), LINE, 1.6)


func _cape() -> void:
	var cape: PackedVector2Array = Ink.curve([6, -49, -9, -50, -20, -40, -30, -24, -45, -8, -47, 2, -36, 0,
		-29, 7, -17, 3, -7, 9, 4, 3, 9, 5, 9, -10, 13, -28, 14, -44])
	Ink.fill(self, cape, Color("147069"))
	Ink.fill_in(self, cape, Ink.curve([-12, -52, -34, -30, -54, 0, -40, 14, -34, -8, -20, -26, -8, -44]), Color("0c4a49"))
	Ink.fill_in(self, cape, Ink.curve([0, -44, -8, -24, -12, 12, 0, 14, 0, -14, 8, -40]), Color("0e5653"))
	Ink.fill_in(self, cape, Ink.curve([-13, -40, -24, -22, -30, -6, -24, -4, -16, -22, -8, -38]), Color("2b938a"))
	# Vagues claires de l'ourlet.
	for i: int in range(5):
		var x: float = -41.0 + i * 10.5
		var y: float = -3.0 + absf(i - 2.0) * -0.9
		Ink.stroke(self, Ink.arc([x, y + 1, x + 2, y - 7, x + 8, y - 8, x + 8, y - 3, x + 5, y - 3]), 1.9, 0.9,
			Color("e9dfbd"))
	Ink.stroke(self, Ink.arc([-32, -15, -22, -18, -12, -13, 0, -17]), 1.5, 0.7, Color("bcd6bd"))
	Ink.outline(self, cape, 2.6, LINE)


func _head() -> void:
	Ink.shape(self, Ink.ellipse(Vector2(7, -57), 18, 15), Color("221d1c"), LINE, 2.0)
	for x: float in [7.0, 17.0]:
		Ink.fill(self, Ink.ellipse(Vector2(x, -53), 3.8, 2.6, 12), Color("e08a2e"))
		Ink.fill(self, Ink.ellipse(Vector2(x + 0.4, -53), 2.0, 1.5, 10), Color("ffe08a"))
	var collar: PackedVector2Array = Ink.curve([-14, -47, 0, -42, 21, -43, 24, -37, 8, -33, -10, -35, -18, -40])
	Ink.shape(self, collar, Color("b83c24"), LINE, 2.0)
	Ink.stroke(self, Ink.arc([-10, -40, 4, -37, 18, -39]), 1.5, 0.6, Color("ea7a55"))


func _hat() -> void:
	draw_set_transform(Vector2(0, -9))
	var hat: PackedVector2Array = Ink.smooth(Ink.pts([-41, -63, -24, -74, -8, -87, 5, -97, 17, -87, 33, -74, 50, -63,
		34, -56, 5, -53, -26, -56]), true, 5)
	Ink.fill(self, hat, Color("d9a457"))
	Ink.fill_in(self, hat, Ink.pts([5, -100, 24, -100, 60, -56, 10, -48, 14, -70]), Color("b17a3c"))
	Ink.fill_in(self, hat, Ink.pts([3, -99, -30, -72, -36, -62, -10, -72]), Color("efc987"))
	for i: int in range(11):
		var t: float = i / 10.0
		var rim: Vector2 = Vector2(lerpf(-38, 47, t), -62.0 + sin(PI * t) * 8.0)
		Ink.stroke(self, PackedVector2Array([Vector2(5, -95), rim]), 0.5, 1.1, Color("7d5226b0"))
	for k: float in [0.42, 0.7, 0.9]:
		Ink.stroke(self, Ink.arc([lerpf(5, -41, k), lerpf(-97, -62, k), 5, lerpf(-97, -52, k), lerpf(5, 50, k),
			lerpf(-97, -62, k)], 10), 0.9, 0.9, Color("7d5226a0"))
	Ink.outline(self, hat, 2.7, LINE)
	draw_set_transform(Vector2.ZERO)
