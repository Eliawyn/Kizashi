extends "res://scripts/view/painters/painter.gd"
## Crabe plié : carapace de papier aux plis anguleux, deux pinces levées.


func _init() -> void:
	super()
	box = Rect2(-70, -78, 140, 100)
	head = 70.0


func _draw() -> void:
	shadow(Vector2(0, 4), 46, 14)
	for side: float in [-1.0, 1.0]:
		_leg(side, -18.0, 10.0)
		_leg(side, -4.0, 16.0)
		_leg(side, 10.0, 12.0)
		_claw(side)
	_shell()
	_face()


func _leg(side: float, y: float, reach: float) -> void:
	var a: Vector2 = Vector2(side * 22.0, y - 8.0)
	var b: Vector2 = Vector2(side * (28.0 + reach), y + 10.0)
	Ink.stroke(self, PackedVector2Array([a, b]), 5.0, 3.2, LINE)
	Ink.stroke(self, PackedVector2Array([a, b]), 2.4, 1.4, Color("d9c7a2"))


func _claw(side: float) -> void:
	var claw: PackedVector2Array = Ink.pts([
		side * 28, -28, side * 48, -46, side * 58, -30, side * 46, -22, side * 52, -8, side * 34, -14])
	Ink.fill(self, claw, Color("c45a3a"))
	Ink.fill_in(self, claw, Ink.pts([side * 40, -44, side * 62, -28, side * 50, -10, side * 42, -18]), Color("8a3424"))
	Ink.outline(self, claw, 2.4, LINE)
	Ink.stroke(self, PackedVector2Array([Vector2(side * 22, -16), Vector2(side * 34, -26)]), 4.0, 3.0, LINE)


func _shell() -> void:
	var shell: PackedVector2Array = Ink.pts([
		0, -52, 28, -40, 38, -18, 30, 2, 0, 10, -30, 2, -38, -18, -28, -40])
	Ink.fill(self, shell, Color("e7d3a4"))
	Ink.fill_in(self, shell, Ink.pts([6, -54, 42, -30, 36, 8, 8, 4, 14, -22]), Color("c4a36a"))
	Ink.stroke(self, PackedVector2Array([Vector2(-20, -28), Vector2(0, -18), Vector2(20, -28)]), 1.8, 1.8, Color("8a7040"))
	Ink.stroke(self, PackedVector2Array([Vector2(-16, -8), Vector2(0, 0), Vector2(16, -8)]), 1.6, 1.6, Color("8a7040"))
	Ink.outline(self, shell, 2.6, LINE)


func _face() -> void:
	for side: float in [-1.0, 1.0]:
		Ink.fill(self, Ink.ellipse(Vector2(side * 10, -34), 4.2, 5.0, 12), Color("211a16"))
		Ink.fill(self, Ink.ellipse(Vector2(side * 10, -35), 1.8, 2.0, 8), Color("f4e2b0"))
	Ink.stroke(self, PackedVector2Array([Vector2(-8, -24), Vector2(0, -20), Vector2(8, -24)]), 1.8, 1.8, LINE)
