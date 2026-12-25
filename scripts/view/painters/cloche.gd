extends "res://scripts/view/painters/painter.gd"
## Cloche-bélier : cloche de bronze patinée aux deux grandes cornes enroulées.

func _init() -> void:
	super()
	box = Rect2(-66, -92, 132, 112)
	head = 84.0


func _draw() -> void:
	shadow(Vector2(0, 3), 43, 15)
	for x: float in [-16.0, 2.0, 18.0]:
		Ink.shape(self, Ink.curve([x - 6, -10, x + 6, -10, x + 7, 6, x, 9, x - 7, 6]), Color("33302a"), LINE, 2.0)
	Ink.stroke(self, Ink.arc([-9, -66, -8, -79, 8, -79, 9, -66]), 6.0, 6.0, LINE)
	Ink.stroke(self, Ink.arc([-9, -66, -8, -78, 8, -78, 9, -66]), 2.6, 2.6, Color("9a8b55"))
	_bell()
	_face()
	for side: float in [-1.0, 1.0]:
		_horn(side)


func _bell() -> void:
	var bell: PackedVector2Array = Ink.curve([0, -69, 17, -65, 27, -50, 30, -28, 36, -9, 30, -1, 0, 4, -30, -1,
		-36, -9, -30, -28, -27, -50, -17, -65])
	Ink.fill(self, bell, Color("8d8250"))
	Ink.fill_in(self, bell, Ink.curve([8, -74, 34, -60, 46, -4, 10, 10, 18, -20, 17, -46]), Color("5f5a39"))
	Ink.fill_in(self, bell, Ink.curve([-12, -66, -4, -62, -14, -40, -18, -14, -28, -12, -24, -44]), Color("bfae6e"))
	for spot: Vector2 in [Vector2(-22, -16), Vector2(20, -52), Vector2(26, -20), Vector2(-6, -60)]:
		Ink.fill_in(self, bell, Ink.ellipse(spot, 8, 5, 12), Color("5d8f7cc0"))
	Ink.stroke(self, Ink.arc([-33, -13, 0, -7, 33, -13]), 2.6, 2.6, LINE)
	Ink.stroke(self, Ink.arc([-32, -18, 0, -12, 32, -18]), 1.4, 1.4, Color("3f3b28"))
	Ink.stroke(self, Ink.arc([-26, -53, 0, -48, 26, -53]), 1.8, 1.8, Color("3f3b28"))
	for i: int in range(5):
		Ink.fill(self, Ink.ellipse(Vector2(-22 + i * 11, -3.6 + absf(i - 2.0) * -1.2), 2.4, 1.9, 10), Color("d9c67e"))
	Ink.outline(self, bell, 2.8, LINE)


func _face() -> void:
	Ink.shape(self, Ink.curve([-17, -41, 0, -37, 17, -41, 15, -29, 0, -25, -15, -29]), Color("211a16"), LINE, 1.8)
	for side: float in [-1.0, 1.0]:
		var eye: PackedVector2Array = Ink.pts([side * 13, -37, side * 4, -33, side * 11, -30.5])
		Ink.fill(self, eye, Color("ffb03a"))


func _horn(side: float) -> void:
	var line: PackedVector2Array = Ink.arc([side * 14, -58, side * 34, -69, side * 53, -57, side * 54, -37, side * 41, -26,
		side * 32, -34, side * 38, -43], 7)
	Ink.stroke(self, line, 15.0, 4.6, LINE)
	Ink.stroke(self, line, 10.6, 1.8, Color("e7d8b0"))
	for i: int in range(3, line.size() - 6, 4):
		var normal: Vector2 = (line[i + 1] - line[i - 1]).normalized().orthogonal()
		var half: float = lerpf(5.4, 1.4, float(i) / line.size())
		Ink.stroke(self, PackedVector2Array([line[i] - normal * half, line[i] + normal * half]), 1.5, 1.0, Color("8a7347"))
