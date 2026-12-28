extends "res://scripts/view/painters/painter.gd"
## Illustration d'une carte d'action, ou coup de pinceau du bouton de fin de tour.

const Art := preload("res://scripts/view/art.gd")
const PALE: Color = Color("f6efdb")

var motif: StringName = &"braise"


func _init(p_motif: StringName = &"braise") -> void:
	super()
	motif = p_motif
	set_pigment(0.16, 0.08, 10.0)
	if _stamp_id() != "" and Art.exists(_stamp_id()):
		material = null


func fit(size: Vector2) -> void:
	box = Rect2(Vector2.ZERO, size)


func _stamp_id() -> String:
	match motif:
		&"braise":
			return "shared/spell_braise.png"
		&"onde":
			return "shared/spell_onde.png"
		&"pas":
			return "shared/spell_pas.png"
		&"baton":
			return "shared/spell_baton.png"
		&"rafale":
			return "shared/spell_rafale.png"
		&"grappin":
			return "shared/spell_grappin.png"
	return ""


func _draw() -> void:
	if motif == &"fin":
		_brush_blot()
		return
	var stamp: String = _stamp_id()
	if stamp != "":
		var tex: Texture2D = Art.texture(stamp)
		if tex != null:
			draw_texture_rect(tex, Art.fitted(tex, box), false)
			return
	var frame: PackedVector2Array = _frame(2.0)
	var colors: Dictionary = {&"braise": Color("a93319"), &"onde": Color("17736f"), &"pas": Color("c3a878"),
		&"baton": Color("66704a"), &"rafale": Color("1d4f86"), &"grappin": Color("5b2d73")}
	Ink.fill(self, frame, colors.get(motif, Color("66704a")))
	# Les scènes sont composées dans un carré de 64, puis cadrées sur la carte.
	var k: float = maxf(box.size.x, box.size.y) / 64.0
	var off: Vector2 = Vector2((box.size.x - 64.0 * k) * 0.5, box.size.y - 64.0 * k)
	var to_card: Transform2D = Transform2D(0.0, Vector2(k, k), 0.0, off)
	match motif:
		&"braise":
			_fire(frame, to_card)
		&"onde":
			_wave(frame, to_card)
		&"pas":
			_steps(frame, to_card)
		&"baton":
			_staff(frame, to_card)
	Ink.outline(self, _frame(4.6), 1.0, Color("f3e5c4b0"))
	Ink.outline(self, frame, 2.2, LINE)


## Coup de pinceau chargé : cœur plein, bouts effilochés à droite et à gauche.
func _brush_blot() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4
	var ink: Color = Color("171b1c")
	var h: float = minf(box.size.y - 4.0, box.size.x * 0.62)
	var top: float = (box.size.y - h) * 0.5
	var w: float = box.size.x
	var core: PackedVector2Array = PackedVector2Array()
	for i: int in range(13):
		var t: float = i / 12.0
		core.append(Vector2(lerpf(5, w - 7, t), top + h * (0.16 - 0.12 * sin(PI * t) + rng.randf_range(-0.025, 0.025))))
	for i: int in range(13):
		var t: float = 1.0 - i / 12.0
		core.append(Vector2(lerpf(4, w - 10, t), top + h * (0.84 + 0.12 * sin(PI * t) + rng.randf_range(-0.025, 0.025))))
	Ink.fill(self, Ink.smooth(core, true, 3), ink)
	for i: int in range(15):
		var y: float = top + h * lerpf(0.1, 0.9, i / 14.0)
		Ink.stroke(self, PackedVector2Array([Vector2(w - 14, y), Vector2(w - rng.randf_range(0.5, 7), y - 1.5)]), 3.4, 0.6, ink)
		Ink.stroke(self, PackedVector2Array([Vector2(10, y), Vector2(rng.randf_range(0.5, 5), y + 1.5)]), 3.4, 0.8, ink)
	for i: int in range(5):
		var y: float = top + h * rng.randf_range(0.14, 0.86)
		var x: float = w * rng.randf_range(0.6, 0.8)
		Ink.stroke(self, PackedVector2Array([Vector2(x, y), Vector2(w - 6, y - 1)]), 0.4, 1.1, Color(PALE, 0.35))


func _frame(inset: float) -> PackedVector2Array:
	var a: Vector2 = Vector2(inset, inset)
	var b: Vector2 = box.size - a
	var r: float = 6.0
	return PackedVector2Array([Vector2(a.x + r, a.y), Vector2(b.x - r, a.y + 0.5), Vector2(b.x - 1.6, a.y + 1.6), Vector2(b.x, a.y + r),
		Vector2(b.x - 0.4, b.y - r), Vector2(b.x - 1.8, b.y - 1.6), Vector2(b.x - r, b.y), Vector2(a.x + r, b.y - 0.4),
		Vector2(a.x + 1.6, b.y - 1.8), Vector2(a.x, b.y - r), Vector2(a.x + 0.5, a.y + r), Vector2(a.x + 1.8, a.y + 1.6)])


func _fire(frame: PackedVector2Array, t: Transform2D) -> void:
	Ink.fill_in(self, frame, t * Ink.curve([0, 64, 4, 40, 14, 26, 12, 42, 22, 30, 24, 8, 34, 20, 34, 34, 44, 24, 42, 6, 54, 22, 52, 40, 62, 30, 66, 64]), Color("d9571f"))
	Ink.fill_in(self, frame, t * Ink.curve([6, 66, 12, 48, 20, 40, 22, 50, 28, 36, 28, 22, 37, 36, 36, 46, 46, 36, 48, 22, 54, 40, 50, 52, 60, 46, 62, 66]), Color("f0892b"))
	Ink.fill_in(self, frame, t * Ink.curve([14, 66, 20, 54, 28, 52, 30, 38, 38, 50, 42, 54, 48, 44, 50, 56, 54, 66]), Color("ffcf66"))
	for p: Vector2 in [Vector2(12, 14), Vector2(20, 20), Vector2(52, 10), Vector2(33, 9), Vector2(58, 20)]:
		draw_circle(t * p, 1.3, Color("ffbf5a"))


func _wave(frame: PackedVector2Array, t: Transform2D) -> void:
	var foam: Color = Color("f1ecd4")
	Ink.fill_in(self, frame, t * Ink.curve([-4, 66, -4, 34, 8, 20, 24, 10, 42, 12, 52, 24, 46, 32, 38, 26, 30, 30, 34, 44, 50, 52, 68, 48, 68, 66]), foam)
	Ink.fill_in(self, frame, t * Ink.curve([-4, 68, -4, 40, 8, 27, 22, 18, 36, 17, 28, 24, 26, 36, 34, 49, 50, 57, 68, 54, 68, 68]), Color("2c8d88"))
	for i: int in range(4):
		var y: float = 30.0 + i * 7.0
		Ink.stroke(self, t * Ink.arc([-2, y + 8, 8, y, 19, y - 5 + i * 2, 25 + i * 3, y + 5]), 1.7, 0.7, foam)
	for i: int in range(7):
		var a: float = -0.5 + i * 0.42
		var p: Vector2 = Vector2(42, 22) + Vector2(cos(a), sin(a)) * 11.0
		Ink.fill_in(self, frame, t * Ink.ellipse(p, 3.6, 3.2, 12), foam)
	for p: Vector2 in [Vector2(56, 12), Vector2(50, 7), Vector2(60, 20), Vector2(12, 12), Vector2(20, 7)]:
		draw_circle(t * p, 1.3, foam)


func _steps(frame: PackedVector2Array, t: Transform2D) -> void:
	for i: int in range(3):
		Ink.fill_in(self, frame, t * Ink.pts([32, 4 + i * 17, 64, 20 + i * 17, 32, 36 + i * 17, 0, 20 + i * 17]), Color("dcc596") if i % 2 == 0 else Color("cdb380"))
		Ink.stroke(self, t * Ink.pts([0, 20 + i * 17, 32, 36 + i * 17, 64, 20 + i * 17]), 1.0, 1.0, Color("7d6540"))
	for step: Array in [[22, 40, 0.5], [35, 30, 0.5], [31, 17, 0.5], [45, 10, 0.5]]:
		var foot: Transform2D = t * Transform2D(step[2], Vector2(step[0], step[1]))
		Ink.fill(self, foot * Ink.curve([-3.4, 5, -3.6, -3, 0, -6.4, 3.6, -3, 3, 5, 0, 7]), Color("23302f"))


func _staff(frame: PackedVector2Array, t: Transform2D) -> void:
	Ink.fill_in(self, frame, t * Ink.curve([-4, 50, 14, 38, 34, 42, 68, 30, 68, 70, -4, 70]), Color("4d5638"))
	for i: int in range(5):
		Ink.stroke(self, t * Ink.arc([8 + i * 6, 46 - i * 2, 22 + i * 7, 34 - i * 5, 42 + i * 4, 32 - i * 7]), 0.6, 2.2 - i * 0.3, Color("e6dbb0a0"))
	Ink.stroke(self, t * Ink.pts([9, 52, 54, 9]), 8.0, 7.0, LINE)
	Ink.stroke(self, t * Ink.pts([10, 51, 53, 10]), 4.4, 3.6, Color("b9793f"))
	for f: float in [0.3, 0.38, 0.46]:
		var p: Vector2 = Vector2(10, 51).lerp(Vector2(53, 10), f)
		Ink.stroke(self, t * PackedVector2Array([p + Vector2(-2.4, -2.4), p + Vector2(2.4, 2.4)]), 2.0, 2.0, Color("b83a24"))
