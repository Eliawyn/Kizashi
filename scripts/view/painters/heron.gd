extends "res://scripts/view/painters/painter.gd"
## Héron d'encre : long cou plié, bec d'encre, ailes de papier.


func _init() -> void:
	super()
	box = Rect2(-58, -128, 116, 148)
	head = 118.0


func _draw() -> void:
	shadow(Vector2(2, 4), 28, 11)
	_legs()
	_wing(true)
	_body()
	_neck()
	_wing(false)
	_head()


func _legs() -> void:
	for x: float in [-6.0, 8.0]:
		Ink.stroke(self, PackedVector2Array([Vector2(x, -18), Vector2(x - 2, 8)]), 3.2, 2.2, LINE)
		Ink.stroke(self, PackedVector2Array([Vector2(x - 8, 8), Vector2(x + 6, 8)]), 2.4, 2.0, LINE)


func _body() -> void:
	var body: PackedVector2Array = Ink.pts([
		-8, -62, 16, -58, 26, -36, 18, -16, -6, -14, -22, -30, -18, -50])
	Ink.fill(self, body, Color("3d4d62"))
	Ink.fill_in(self, body, Ink.pts([4, -64, 30, -40, 22, -14, 8, -20]), Color("243140"))
	Ink.outline(self, body, 2.5, LINE)


func _wing(back: bool) -> void:
	var wing: PackedVector2Array = Ink.pts([
		-4, -54, -28, -70, -46, -48, -30, -28, -10, -34]) if back else Ink.pts([
		8, -50, 30, -66, 44, -42, 26, -24, 10, -32])
	Ink.fill(self, wing, Color("d9c7a2") if back else Color("efe2c4"))
	Ink.stroke(self, PackedVector2Array([wing[1], wing[2], wing[3]]), 1.6, 1.6, Color("8a7040"))
	Ink.outline(self, wing, 2.2, LINE)


func _neck() -> void:
	var neck: PackedVector2Array = Ink.curve([-6, -60, -18, -78, -8, -96, 8, -100, 14, -86, 4, -70, 2, -58])
	Ink.fill(self, neck, Color("4a5c72"))
	Ink.outline(self, neck, 2.2, LINE)


func _head() -> void:
	var head_shape: PackedVector2Array = Ink.pts([-2, -108, 16, -112, 22, -100, 10, -92, -6, -96])
	Ink.fill(self, head_shape, Color("2a3848"))
	Ink.outline(self, head_shape, 2.2, LINE)
	var beak: PackedVector2Array = Ink.pts([18, -104, 46, -98, 18, -94])
	Ink.fill(self, beak, Color("1b2526"))
	Ink.outline(self, beak, 1.8, LINE)
	Ink.fill(self, Ink.ellipse(Vector2(8, -102), 2.6, 2.8, 10), Color("f0c14a"))
	Ink.stroke(self, PackedVector2Array([Vector2(-2, -110), Vector2(-10, -122), Vector2(2, -112)]), 2.0, 1.4, Color("1b2526"))
