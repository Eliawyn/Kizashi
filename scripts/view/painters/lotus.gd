extends "res://scripts/view/painters/painter.gd"
## Lotus flottant : corolle de papier plié, cœur lumineux, posé sur l'eau.


func _init() -> void:
	super()
	box = Rect2(-64, -86, 128, 108)
	head = 78.0


func _draw() -> void:
	shadow(Vector2(0, 6), 40, 12)
	_pad()
	_petal(-1.0, true)
	_petal(1.0, true)
	_petal(0.0, false)
	_heart()


func _pad() -> void:
	var pad: PackedVector2Array = Ink.ellipse(Vector2(0, 2), 40, 12, 20)
	Ink.fill(self, pad, Color("3f6b4a"))
	Ink.outline(self, pad, 2.0, LINE)
	Ink.stroke(self, PackedVector2Array([Vector2(-18, 2), Vector2(16, 0)]), 1.4, 1.4, Color("2a4a34"))


func _petal(side: float, back: bool) -> void:
	var petal: PackedVector2Array
	if side == 0.0:
		petal = Ink.pts([0, -70, 16, -48, 10, -22, 0, -16, -10, -22, -16, -48])
	elif back:
		petal = Ink.pts([side * 6, -58, side * 34, -62, side * 42, -36, side * 22, -18, side * 4, -28])
	else:
		petal = Ink.pts([side * 4, -50, side * 28, -40, side * 24, -16, side * 6, -14])
	Ink.fill(self, petal, Color("f0d0d8") if not back else Color("e4b8c4"))
	Ink.stroke(self, PackedVector2Array([petal[0], petal[2]]), 1.5, 1.5, Color("b07080"))
	Ink.outline(self, petal, 2.2, LINE)


func _heart() -> void:
	Ink.fill(self, Ink.ellipse(Vector2(0, -28), 12, 10, 16), Color("f0c14a"))
	Ink.outline(self, Ink.ellipse(Vector2(0, -28), 12, 10, 16), 2.0, LINE)
	Ink.fill(self, Ink.ellipse(Vector2(0, -28), 5, 4, 12), Color("fff1b0"))
	for side: float in [-1.0, 1.0]:
		Ink.fill(self, Ink.ellipse(Vector2(side * 5, -32), 1.8, 2.0, 8), Color("3a2418"))
