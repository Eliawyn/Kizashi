extends "res://scripts/view/painters/painter.gd"
## Gardien du seuil : haute statue de pierre, sceaux sur le torse, bras croisés.


func _init() -> void:
	super()
	box = Rect2(-62, -140, 124, 162)
	head = 128.0


func _draw() -> void:
	shadow(Vector2(0, 4), 40, 14)
	_base()
	_body()
	_arms()
	_head()
	_seals()


func _base() -> void:
	var base: PackedVector2Array = Ink.pts([-28, -8, 28, -8, 34, 8, -34, 8])
	Ink.fill(self, base, Color("6a6458"))
	Ink.outline(self, base, 2.4, LINE)


func _body() -> void:
	var body: PackedVector2Array = Ink.pts([
		-22, -96, 22, -96, 28, -70, 24, -12, -24, -12, -28, -70])
	Ink.fill(self, body, Color("8a8474"))
	Ink.fill_in(self, body, Ink.pts([6, -98, 32, -70, 28, -10, 10, -16]), Color("5e5a50"))
	Ink.stroke(self, PackedVector2Array([Vector2(-16, -70), Vector2(16, -70)]), 1.6, 1.6, Color("4a463c"))
	Ink.outline(self, body, 2.6, LINE)


func _arms() -> void:
	for side: float in [-1.0, 1.0]:
		var arm: PackedVector2Array = Ink.pts([
			side * 22, -78, side * 40, -70, side * 36, -40, side * 18, -46])
		Ink.fill(self, arm, Color("7a7466"))
		Ink.outline(self, arm, 2.2, LINE)


func _head() -> void:
	var head_shape: PackedVector2Array = Ink.pts([-16, -118, 16, -118, 20, -96, 0, -88, -20, -96])
	Ink.fill(self, head_shape, Color("9a9484"))
	Ink.outline(self, head_shape, 2.4, LINE)
	for side: float in [-1.0, 1.0]:
		Ink.fill(self, Ink.ellipse(Vector2(side * 7, -106), 3.2, 3.6, 10), Color("1b2526"))
		Ink.fill(self, Ink.ellipse(Vector2(side * 7, -107), 1.4, 1.5, 8), Color("d8c070"))
	var crown: PackedVector2Array = Ink.pts([-18, -118, -10, -132, 0, -122, 10, -134, 18, -118])
	Ink.fill(self, crown, Color("c4a050"))
	Ink.outline(self, crown, 2.0, LINE)


func _seals() -> void:
	for i: int in range(2):
		var at: Vector2 = Vector2(-8.0 + i * 16.0, -52.0)
		Ink.fill(self, Ink.ellipse(at, 7, 7, 14), Color("af3b20"))
		Ink.outline(self, Ink.ellipse(at, 7, 7, 14), 1.6, LINE)
		Ink.stroke(self, PackedVector2Array([at + Vector2(-3, 0), at + Vector2(3, 0)]), 1.6, 1.6, Color("f6efdb"))
