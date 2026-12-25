extends "res://scripts/view/painters/painter.gd"
## Socle flottant : 63 dalles stables, parois visibles sur x = 6 et y = 8 seulement.

const IsoGrid := preload("res://scripts/core/iso_grid.gd")

const MOSS: Array[Color] = [Color("5f6e2b"), Color("7e8c37"), Color("a3ab4c")]
## four, marais ou seuil. Change les dalles, pas la grille.
var theme: StringName = &"four"


func _init() -> void:
	super()
	set_pigment(0.09, 0.09, 26.0)
	box = Rect2(Vector2.ZERO, IsoGrid.FRAME)


func _draw() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7139
	_underside(rng)
	_walls(rng)
	for i: int in range(IsoGrid.COLS * IsoGrid.ROWS):
		_slab(Vector2i(i % IsoGrid.COLS, i / IsoGrid.COLS), rng)
	_joints(rng)
	_rim(rng)


## Frange rocheuse purement décorative sous les parois de 27 unités.
func _underside(rng: RandomNumberGenerator) -> void:
	var left: Vector2 = Vector2(29, 347)
	var bottom: Vector2 = Vector2(372, 550)
	var right: Vector2 = Vector2(813, 289)
	for pair: Array in [[left, bottom], [bottom, right]]:
		var from: Vector2 = pair[0]
		var to: Vector2 = pair[1]
		var chunks: Array[PackedVector2Array] = []
		var t: float = 0.0
		while t < 0.99:
			var next: float = minf(1.0, t + rng.randf_range(0.035, 0.1))
			if next > 0.96:
				next = 1.0
			var a: Vector2 = from.lerp(to, t) + Vector2(0, 18)
			var b: Vector2 = from.lerp(to, next) + Vector2(0, 18)
			var middle: float = 1.0 - absf(t + next - 1.0)
			var deep: float = 14.0 + rng.randf_range(0, 13) + middle * 15.0
			var wide: float = absf(b.x - a.x)
			chunks.append(PackedVector2Array([a, b, b + Vector2(-wide * rng.randf_range(0.0, 0.12), deep * rng.randf_range(0.55, 0.85)),
				a.lerp(b, rng.randf_range(0.6, 0.8)) + Vector2(0, deep),
				a.lerp(b, rng.randf_range(0.2, 0.45)) + Vector2(0, deep * rng.randf_range(0.8, 1.1)),
				a + Vector2(wide * rng.randf_range(0.0, 0.12), deep * rng.randf_range(0.4, 0.7))]))
			t = next
		var base: Color = Color("56564c") if from == left else Color("434845")
		for rock: PackedVector2Array in chunks:
			Ink.fill(self, rock, base.lightened(rng.randf_range(0.0, 0.1)))
			Ink.fill_in(self, rock, PackedVector2Array([rock[1], rock[2], rock[3], rock[0].lerp(rock[1], 0.62)]), base.darkened(0.3))
			Ink.stroke(self, PackedVector2Array([rock[0].lerp(rock[1], 0.3), rock[4].lerp(rock[0], 0.25)]), 1.3, 0.5, Color("22282799"))
			Ink.outline(self, rock, 2.0, LINE)


func _walls(rng: RandomNumberGenerator) -> void:
	var down: Vector2 = Vector2(0, IsoGrid.EDGE_DEPTH)
	for x: int in range(IsoGrid.COLS):
		var d: PackedVector2Array = IsoGrid.diamond(Vector2i(x, IsoGrid.ROWS - 1))
		_wall(d[3], d[2], down, Color("8b8069"), rng)
	for y: int in range(IsoGrid.ROWS):
		var d: PackedVector2Array = IsoGrid.diamond(Vector2i(IsoGrid.COLS - 1, y))
		_wall(d[2], d[1], down, Color("5d605a"), rng)


func _wall(a: Vector2, b: Vector2, down: Vector2, color: Color, rng: RandomNumberGenerator) -> void:
	var face: PackedVector2Array = PackedVector2Array([a, b, b + down, a + down])
	Ink.fill(self, face, color.darkened(rng.randf_range(0.0, 0.12)))
	for i: int in range(5):
		var t: float = rng.randf()
		var top: Vector2 = a.lerp(b, t) + down * rng.randf_range(0.0, 0.35)
		var wide: float = rng.randf_range(4, 11)
		Ink.fill_in(self, face, PackedVector2Array([top, top + Vector2(wide, 2), top + Vector2(wide * 0.6, 24), top + Vector2(-2, 18)]),
			color.darkened(rng.randf_range(0.18, 0.42)))
	for i: int in range(3):
		var t: float = rng.randf_range(0.1, 0.9)
		var top: Vector2 = a.lerp(b, t)
		Ink.stroke(self, PackedVector2Array([top, top + down * 0.5 + Vector2(rng.randf_range(-4, 4), 0),
			top + down * rng.randf_range(0.8, 1.0)]), 1.5, 0.6, Color("23292899"))
	Ink.stroke(self, PackedVector2Array([a + Vector2(0, 2.4), b + Vector2(0, 2.4)]), 1.6, 1.6, color.lightened(0.28))
	Ink.stroke(self, PackedVector2Array([a, a + down]), 1.6, 1.4, LINE)
	Ink.stroke(self, PackedVector2Array([a + down, b + down]), 2.4, 2.4, LINE)


func _slab(cell: Vector2i, rng: RandomNumberGenerator) -> void:
	var stones: Array[Color] = [Color("e4d6b8"), Color("ece0c5"), Color("dccdac"), Color("e8d9b9"), Color("d8caab")]
	if theme == &"marais":
		stones = [Color("c9d2b4"), Color("d5dcc0"), Color("b7c4a4"), Color("cfd6b6"), Color("b3c0a0")]
	elif theme == &"seuil":
		stones = [Color("cfc6b4"), Color("d8d0c0"), Color("c2b8a6"), Color("d2c8b6"), Color("bbb2a2")]
	var d: PackedVector2Array = IsoGrid.diamond(cell)
	var tone: Color = stones[rng.randi_range(0, 4)]
	Ink.fill(self, d, tone)
	var c: Vector2 = IsoGrid.center(cell)
	for i: int in range(2):
		var at: Vector2 = c + Vector2(rng.randf_range(-24, 24), rng.randf_range(-12, 12))
		Ink.fill_in(self, d, Ink.blob(rng, at, rng.randf_range(12, 28), rng.randf_range(6, 13), 0.3), tone.darkened(rng.randf_range(0.03, 0.08)))
	# Arête éclairée au nord-ouest, ombrée au sud-est.
	Ink.stroke(self, PackedVector2Array([d[3].lerp(c, 0.07), d[0].lerp(c, 0.07)]), 1.6, 1.6, Color("fff7e299"))
	Ink.stroke(self, PackedVector2Array([d[2].lerp(c, 0.06), d[1].lerp(c, 0.06)]), 1.6, 1.6, Color("8d7c5c70"))
	if rng.randf() < 0.42:
		var from: Vector2 = d[rng.randi_range(0, 3)].lerp(d[rng.randi_range(0, 3)], 0.4).lerp(c, 0.12)
		var line: PackedVector2Array = PackedVector2Array([from])
		for i: int in range(rng.randi_range(2, 4)):
			line.append(line[line.size() - 1] + (c - from) * 0.3 + Vector2(rng.randf_range(-7, 7), rng.randf_range(-4, 4)))
		Ink.stroke(self, line, 1.3, 0.4, Color("6e5f4699"))
	for i: int in range(rng.randi_range(1, 4)):
		draw_circle(c + Vector2(rng.randf_range(-22, 22), rng.randf_range(-11, 11)), rng.randf_range(0.5, 1.1), Color("7a6a4d80"))


func _joints(rng: RandomNumberGenerator) -> void:
	for x: int in range(IsoGrid.COLS + 1):
		_joint(IsoGrid.center_f(Vector2(x - 0.5, -0.5)), IsoGrid.center_f(Vector2(x - 0.5, IsoGrid.ROWS - 0.5)),
			x == 0 or x == IsoGrid.COLS, IsoGrid.ROWS, rng)
	for y: int in range(IsoGrid.ROWS + 1):
		_joint(IsoGrid.center_f(Vector2(-0.5, y - 0.5)), IsoGrid.center_f(Vector2(IsoGrid.COLS - 0.5, y - 0.5)),
			y == 0 or y == IsoGrid.ROWS, IsoGrid.COLS, rng)


func _joint(a: Vector2, b: Vector2, border: bool, cells: int, rng: RandomNumberGenerator) -> void:
	var line: PackedVector2Array = PackedVector2Array()
	for i: int in range(cells * 3 + 1):
		var jitter: float = 0.0 if i % 3 == 0 else rng.randf_range(-0.7, 0.7)
		line.append(a.lerp(b, float(i) / (cells * 3)) + Vector2(0, jitter))
	if border:
		Ink.stroke(self, line, 2.6, 2.6, LINE)
	else:
		Ink.stroke(self, line, 1.8, 1.8, Color("6a5b44"))


## Mousses et cailloux du pourtour. Aucun détail ne recouvre le centre d'une dalle.
func _rim(rng: RandomNumberGenerator) -> void:
	var corners: PackedVector2Array = PackedVector2Array([Vector2(470, 86), Vector2(813, 289), Vector2(372, 550), Vector2(29, 347)])
	for side: int in range(4):
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side + 1) % 4]
		for k: int in range(9 if side == 1 or side == 2 else 7):
			var at: Vector2 = a.lerp(b, rng.randf_range(0.03, 0.97))
			_moss(rng, at, rng.randf_range(9, 21), side == 1 or side == 2)
		if side == 0 or side == 3:
			for k: int in range(8):
				var at: Vector2 = a.lerp(b, rng.randf_range(0.04, 0.96)) + Vector2(0, -3)
				_pebble(rng, at, rng.randf_range(5, 13))
	for k: int in range(9):
		var x: int = rng.randi_range(0, 7)
		var y: int = rng.randi_range(0, 9)
		_moss(rng, IsoGrid.center_f(Vector2(x - 0.5, y - 0.5)), 6.0, false)


func _moss(rng: RandomNumberGenerator, at: Vector2, size: float, hangs: bool) -> void:
	for i: int in range(int(size)):
		var p: Vector2 = at + Vector2(rng.randf_range(-size, size), rng.randf_range(-size, size) * 0.42)
		Ink.fill(self, Ink.blob(rng, p, rng.randf_range(2, 5), rng.randf_range(1.3, 2.7), 0.3, 6), MOSS[mini(2, i * 3 / int(size))])
	if hangs:
		for i: int in range(3):
			var p: Vector2 = at + Vector2(rng.randf_range(-size, size) * 0.6, 2)
			Ink.stroke(self, Ink.arc([p.x, p.y, p.x + 2, p.y + 9, p.x - 1, p.y + rng.randf_range(16, 34)]), 4.0, 0.8, MOSS[i])


func _pebble(rng: RandomNumberGenerator, at: Vector2, size: float) -> void:
	var rock: PackedVector2Array = PackedVector2Array([at + Vector2(-size, 2), at + Vector2(-size * 0.7, -size * 0.7),
		at + Vector2(rng.randf_range(-0.2, 0.3) * size, -size * rng.randf_range(1.0, 1.4)), at + Vector2(size * 0.8, -size * 0.6),
		at + Vector2(size, 2)])
	Ink.fill(self, rock, Color("6f736b"))
	Ink.fill_in(self, rock, PackedVector2Array([at + Vector2(0, -size * 1.6), at + Vector2(size * 1.4, -size), at + Vector2(size, 4), at + Vector2(2, 4)]), Color("474c49"))
	Ink.outline(self, rock, 1.8, LINE)
