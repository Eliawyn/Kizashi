extends "res://scripts/view/painters/painter.gd"
## Encensoir : brûle-parfum sur trois pieds, couronné d'un halo de fumée.

func _init() -> void:
	super()
	box = Rect2(-62, -106, 124, 126)
	head = 98.0


func _draw() -> void:
	shadow(Vector2(0, 3), 40, 14)
	_halo(true)
	for x: float in [-20.0, 0.0, 20.0]:
		var lean: float = 4.0 * signf(x)
		Ink.shape(self, Ink.curve([x - 6, -17, x + 6, -17, x + 5 + lean, -4, x + 6 + lean, 7, x - 6 + lean, 7, x - 5 + lean, -4]),
			Color("5a3022"), LINE, 2.0)
	for side: float in [-1.0, 1.0]:
		var ear: PackedVector2Array = Ink.arc([side * 26, -34, side * 41, -39, side * 42, -23, side * 27, -20])
		Ink.stroke(self, ear, 6.4, 6.0, LINE)
		Ink.stroke(self, ear, 2.8, 2.4, Color("c78a4a"))
	_bowl()
	_lid()
	_halo(false)


func _bowl() -> void:
	var bowl: PackedVector2Array = Ink.curve([-31, -38, 0, -34, 31, -38, 33, -24, 22, -11, 0, -7, -22, -11, -33, -24])
	Ink.fill(self, bowl, Color("b0603c"))
	Ink.fill_in(self, bowl, Ink.curve([8, -40, 40, -40, 34, -6, 0, 0, 12, -16]), Color("7f3f28"))
	Ink.fill_in(self, bowl, Ink.curve([-30, -36, -14, -34, -20, -20, -28, -20]), Color("d58c5c"))
	Ink.stroke(self, Ink.arc([-29, -20, -20, -25, -10, -19, 0, -24, 10, -19, 20, -25, 29, -20]), 1.9, 1.9, Color("efcf8f"))
	Ink.outline(self, bowl, 2.7, LINE)
	for side: float in [-1.0, 1.0]:
		Ink.fill(self, Ink.ellipse(Vector2(side * 9, -30), 4.6, 2.9, 12), Color("211a16"))
		Ink.fill(self, Ink.ellipse(Vector2(side * 9, -30), 2.6, 1.7, 10), Color("ffb84a"))


func _lid() -> void:
	var lid: PackedVector2Array = Ink.curve([-29, -39, -22, -54, -8, -62, 8, -62, 22, -54, 29, -39, 0, -35])
	Ink.fill(self, lid, Color("9c5235"))
	Ink.fill_in(self, lid, Ink.curve([6, -66, 34, -56, 34, -34, 12, -34, 16, -50]), Color("713722"))
	for hole: Vector2 in [Vector2(-15, -47), Vector2(0, -49), Vector2(15, -47)]:
		Ink.fill(self, Ink.ellipse(hole, 4.2, 4.8, 12), Color("2a1510"))
		Ink.fill(self, Ink.ellipse(hole + Vector2(0, 1.4), 2.4, 2.4, 10), Color("ff9440"))
	Ink.outline(self, lid, 2.5, LINE)
	Ink.shape(self, Ink.ellipse(Vector2(0, -66), 6, 5), Color("d9a457"), LINE, 2.0)


## Anneau de volutes en deux moitiés, derrière puis devant le couvercle.
func _halo(back: bool) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11 if back else 12
	var puffs: Array[Vector3] = []
	for i: int in range(9):
		var t: float = PI * (i + 0.5) / 9.0 + (PI if back else 0.0)
		puffs.append(Vector3(cos(t) * 42.0, -80.0 + sin(t) * 13.0, rng.randf_range(6.0, 9.5)))
	for p: Vector3 in puffs:
		Ink.fill(self, Ink.ellipse(Vector2(p.x, p.y), p.z + 1.9, p.z * 0.78 + 1.9, 16), Color("4e6063"))
	for p: Vector3 in puffs:
		Ink.fill(self, Ink.ellipse(Vector2(p.x, p.y), p.z, p.z * 0.78, 16), Color("cfd3c6") if back else Color("e9eadd"))
	if back:
		Ink.stroke(self, Ink.arc([0, -70, -7, -80, 5, -88, -3, -98, 3, -104]), 5.0, 0.8, Color("8b9a98a0"))
