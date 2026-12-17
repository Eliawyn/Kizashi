class_name Pawn
extends Node2D
## A unit on the board: a small character standing on its slab, with a
## health bar at its feet. Display only: it walks to the positions it is
## given, the combat state decides where it is.
## It breathes, hops and flinches. Enemies are shadow yōkai with glowing eyes; the player is a
## wanderer carrying a lantern.

enum Shape { CIRCLE, DIAMOND, TRIANGLE, SQUARE, OCTAGON }

const SHAPE_NAMES := {&"circle": Shape.CIRCLE, &"diamond": Shape.DIAMOND, &"triangle": Shape.TRIANGLE, &"square": Shape.SQUARE, &"octagon": Shape.OCTAGON}

const STEP_TIME := 0.15
const HP_BACK := Color(0.02, 0.02, 0.04, 0.75)
const HP_LOSS := Ink.EMBER
const SAFE := Ink.GOOD
const BURN := Ink.FIRE
const CLOAK := Color("#1d222d")
const CLOAK_LIGHT := Color("#2b3241")
const HAT := Color("#43372a")
const BODY := Color("#0c0e14")
const BONE := Color("#d8cfba")

@export var color := Color("#f2c14e")
@export var shape := Shape.CIRCLE
## Who this is: &"player", or an enemy id (&"brute", &"archer",
## &"charger", &"bomber"). Picks the character drawn.
@export var kind: StringName = &"player"

## 1 looks right, -1 looks left.
var facing := 1.0:
	set(value):
		facing = value
		queue_redraw()
## Size unit of the character at the front row (it stands about 2.4
## radii tall).
var radius := 20.0:
	set(value):
		radius = value
		queue_redraw()
var hp := 0:
	set(value):
		hp = value
		queue_redraw()
var max_hp := 0:
	set(value):
		max_hp = value
		queue_redraw()
## Damage the spell being aimed would deal: shown on the health bar and
## as a "-N" above the unit (0 = no preview).
var preview_damage := 0:
	set(value):
		preview_damage = value
		queue_redraw()
## Semi-transparent body without health bar (drag preview). While
## moving, `preview_damage` on the ghost is what ending the turn there
## would cost ("Safe" when nothing).
var ghost := false:
	set(value):
		ghost = value
		queue_redraw()
## Burn turns left (0 = not burning): a flame badge with the count.
var burn := 0:
	set(value):
		burn = value
		queue_redraw()

var _tween: Tween
var _time := randf() * 10.0
## 0..1 height of the current hop while walking.
var _hop := 0.0
## 1 right after a hit, fading: shakes the body.
var _shake := 0.0
## Opacity of the drawing (ghosts are faint).
var _a := 1.0


func _process(delta: float) -> void:
	_time += delta
	var board := get_parent() as Board
	if board != null:
		scale = Vector2.ONE * board.depth_scale(position.y)
	queue_redraw()


func _c(c: Color) -> Color:
	return Color(c, c.a * _a)


func _draw() -> void:
	var r := radius
	_a = 0.4 if ghost else 1.0
	var floating := kind == &"bomber"
	var lift := _hop + (0.4 if floating else 0.0)
	Ink.ellipse(self, Vector2.ZERO, Vector2(r * 0.7, r * 0.2) * (1.0 - lift * 0.3), _c(Color(Ink.SHADOW, 0.65)))
	if kind != &"player" and not ghost:
		var flick := 0.6 + 0.25 * sin(_time * 6.0) * sin(_time * 2.3)
		Ink.glow(self, Vector2(0, -r * 0.3), r * 1.3, Color(Ink.VERMILION, 0.9), flick)
	var bob := sin(_time * (2.0 if not floating else 1.5)) * r * (0.035 if not floating else 0.12)
	var breathe := sin(_time * 2.0) * 0.02
	var shake := sin(_time * 70.0) * _shake * r * 0.18
	var offset := Vector2(shake, bob - _hop * r * 0.6 - (r * 0.35 if floating else 0.0))
	draw_set_transform(offset, 0.0, Vector2(facing * (1.0 + breathe), 1.0 - breathe))
	match kind:
		&"player":
			_draw_player(r)
		&"archer":
			_draw_archer(r)
		&"charger":
			_draw_charger(r)
		&"bomber":
			_draw_bomber(r)
		_:
			_draw_brute(r)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_a = 1.0
	if burn > 0 and not ghost:
		_draw_burn()
	if ghost and preview_damage >= 0 and max_hp == 0:
		_label("-%d" % preview_damage if preview_damage > 0 else "Safe", HP_LOSS if preview_damage > 0 else SAFE)
	if max_hp > 0 and not ghost:
		var bar := Rect2(Vector2(-r * 0.65, r * 0.3), Vector2(r * 1.3, maxf(5.0, r * 0.11)))
		var after := maxi(0, hp - preview_damage)
		var fill := Ink.TEXT if kind == &"player" else Ink.VERMILION
		draw_rect(bar.grow(2.0), HP_BACK)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(after) / max_hp, 0.0, 1.0), bar.size.y)), fill)
		if preview_damage > 0:
			var from := bar.size.x * float(after) / max_hp
			var to := bar.size.x * clampf(float(hp) / max_hp, 0.0, 1.0)
			var blink := 0.55 + 0.45 * sin(_time * 10.0)
			draw_rect(Rect2(bar.position + Vector2(from, 0), Vector2(to - from, bar.size.y)), Color(HP_LOSS, blink))
			_label("KO" if after == 0 else "-%d" % preview_damage, HP_LOSS)


func _poly(points: Array, fill: Color, r: float) -> PackedVector2Array:
	var packed := PackedVector2Array()
	for p: Vector2 in points:
		packed.append(p * r)
	draw_colored_polygon(packed, _c(fill))
	return packed


func _edge(points: Array, color: Color, r: float, width: float) -> void:
	var packed := PackedVector2Array()
	for p: Vector2 in points:
		packed.append(p * r)
	draw_polyline(packed, _c(color), width, true)


func _oval(c: Vector2, radii: Vector2, fill: Color) -> void:
	var points := PackedVector2Array()
	for i in 28:
		points.append(c + Vector2.from_angle(TAU * i / 28.0) * radii)
	draw_colored_polygon(points, _c(fill))


## A glowing eye: halo, then the hot core.
func _eye(c: Vector2, r: float, col: Color) -> void:
	if not ghost:
		Ink.glow(self, c, r * 4.0, col, 0.9)
	draw_circle(c, r, _c(col))
	draw_circle(c, r * 0.45, _c(Color(1.0, 0.95, 0.85)))


## The wanderer: a dark travelling cloak lit on one side by the lantern
## held out on a staff, a pale scarf streaming back, a wide straw kasa
## hiding all but two pale eyes.
func _draw_player(r: float) -> void:
	var w := maxf(2.0, r * 0.06)
	var flutter := sin(_time * 4.0) * 0.08
	_edge([Vector2(-0.1, -1.3), Vector2(-0.6, -1.25 + flutter), Vector2(-1.05, -1.1 - flutter), Vector2(-1.35, -1.2 + flutter)], BONE, r, r * 0.14)
	_poly([Vector2(-0.58, 0.0), Vector2(-0.38, -0.8), Vector2(-0.3, -1.35), Vector2(0.3, -1.35), Vector2(0.4, -0.8), Vector2(0.58, 0.0)], CLOAK, r)
	_poly([Vector2(0.05, 0.0), Vector2(0.15, -1.3), Vector2(0.3, -1.35), Vector2(0.4, -0.8), Vector2(0.58, 0.0)], CLOAK_LIGHT, r)
	_edge([Vector2(0.3, -1.35), Vector2(0.4, -0.8), Vector2(0.58, 0.0)], Color(Ink.LANTERN, 0.55), r, w)
	_poly([Vector2(-0.32, -1.42), Vector2(0.32, -1.42), Vector2(0.3, -1.26), Vector2(-0.3, -1.26)], BONE, r)
	# Staff and lantern.
	draw_line(Vector2(0.38, -0.75) * r, Vector2(0.7, -2.0) * r, _c(Color("#6e5b42")), maxf(2.0, r * 0.07), true)
	var lamp := Vector2(0.86, -1.72) * r
	draw_line(Vector2(0.7, -2.0) * r, lamp + Vector2(0, -r * 0.16), _c(Color("#6e5b42")), maxf(1.5, r * 0.03), true)
	var flicker := 0.85 + 0.15 * sin(_time * 9.0) * sin(_time * 3.7)
	if not ghost:
		Ink.glow(self, lamp, r * 2.2, Ink.LANTERN, flicker * 1.2)
	_oval(lamp, Vector2(0.13, 0.17) * r, Color(Ink.LANTERN, flicker))
	draw_rect(Rect2(lamp + Vector2(-0.09, -0.21) * r, Vector2(0.18, 0.06) * r), _c(BODY))
	draw_rect(Rect2(lamp + Vector2(-0.09, 0.15) * r, Vector2(0.18, 0.05) * r), _c(BODY))
	# Face in the hat's shadow, then the kasa.
	_oval(Vector2(0, -1.55) * r, Vector2(0.26, 0.2) * r, BODY)
	draw_circle(Vector2(0.06, -1.52) * r, r * 0.04, _c(BONE))
	draw_circle(Vector2(0.18, -1.52) * r, r * 0.04, _c(BONE))
	_poly([Vector2(-0.82, -1.62), Vector2(0.82, -1.62), Vector2(0.0, -2.25)], HAT, r)
	_edge([Vector2(-0.82, -1.62), Vector2(0.82, -1.62)], Color(Ink.LANTERN, 0.45), r, w)
	_edge([Vector2(0.0, -2.25), Vector2(0.82, -1.62)], Color(Ink.LANTERN, 0.3), r, w * 0.7)


## Oni: a hunched mass of shadow with bone horns, burning eyes, fangs,
## and a studded club.
func _draw_brute(r: float) -> void:
	var w := maxf(2.0, r * 0.06)
	draw_line(Vector2(0.65, -0.55) * r, Vector2(1.05, -2.0) * r, _c(Color("#1b1e26")), r * 0.2, true)
	for k in 3:
		var p := Vector2(0.65, -0.55).lerp(Vector2(1.05, -2.0), 0.55 + k * 0.17) * r
		draw_circle(p + Vector2(r * 0.1, 0), r * 0.05, _c(BONE))
	_poly([Vector2(-0.4, -1.75), Vector2(-0.62, -2.25), Vector2(-0.2, -1.85)], BONE, r)
	_poly([Vector2(0.4, -1.75), Vector2(0.62, -2.25), Vector2(0.2, -1.85)], BONE, r)
	_poly([Vector2(-0.72, 0.0), Vector2(0.72, 0.0), Vector2(0.9, -1.1), Vector2(0.55, -1.85), Vector2(-0.55, -1.85), Vector2(-0.9, -1.1)], BODY, r)
	_edge([Vector2(-0.9, -1.1), Vector2(-0.55, -1.85), Vector2(0.55, -1.85), Vector2(0.9, -1.1)], Color(Ink.VERMILION, 0.45), r, w)
	_eye(Vector2(0.02, -1.4) * r, r * 0.09, Ink.EMBER)
	_eye(Vector2(0.36, -1.4) * r, r * 0.09, Ink.EMBER)
	for x in [0.0, 0.16, 0.32]:
		_poly([Vector2(x - 0.04, -1.08), Vector2(x + 0.1, -1.08), Vector2(x + 0.03, -0.9)], BONE, r)


## Karasu-tengu: a slender black crow-man, folded wings, a gold beak and
## a tall pale bow.
func _draw_archer(r: float) -> void:
	var w := maxf(2.0, r * 0.06)
	_poly([Vector2(-0.2, -1.5), Vector2(-0.85, -1.0), Vector2(-0.7, -0.2), Vector2(-0.25, -0.5)], Color("#151821"), r)
	_poly([Vector2(-0.45, 0.0), Vector2(0.45, 0.0), Vector2(0.25, -1.45), Vector2(-0.25, -1.45)], BODY, r)
	_edge([Vector2(0.25, -1.45), Vector2(0.45, 0.0)], Color(Ink.VERMILION, 0.4), r, w)
	_oval(Vector2(0, -1.72) * r, Vector2(0.3, 0.3) * r, BODY)
	draw_rect(Rect2(Vector2(-0.12, -2.12) * r, Vector2(0.24, 0.16) * r), _c(BODY))
	_poly([Vector2(0.2, -1.8), Vector2(0.72, -1.62), Vector2(0.2, -1.56)], Ink.GOLD, r)
	_eye(Vector2(0.12, -1.8) * r, r * 0.07, Ink.EMBER)
	var bow_c := Vector2(0.35, -1.0) * r
	draw_arc(bow_c, r * 0.95, -PI * 0.42, PI * 0.42, 20, _c(BONE), maxf(2.0, r * 0.07), true)
	draw_line(bow_c + Vector2.from_angle(-PI * 0.42) * r * 0.95, bow_c + Vector2.from_angle(PI * 0.42) * r * 0.95, _c(Color(BONE, 0.5)), maxf(1.0, r * 0.025), true)


## Inoshishi: a low, heavy boar of shadow with a bristling ridge, pale
## tusks and one burning eye.
func _draw_charger(r: float) -> void:
	var w := maxf(2.0, r * 0.06)
	for x in [-0.6, -0.2, 0.25, 0.6]:
		draw_rect(Rect2(Vector2(x - 0.1, -0.35) * r, Vector2(0.2, 0.35) * r), _c(BODY))
	for i in 6:
		var x := -0.75 + i * 0.25
		_poly([Vector2(x - 0.14, -0.95), Vector2(x + 0.02, -1.35 - 0.05 * sin(i)), Vector2(x + 0.14, -0.95)], BODY, r)
	_oval(Vector2(0, -0.72) * r, Vector2(1.0, 0.5) * r, BODY)
	_oval(Vector2(0.95, -0.62) * r, Vector2(0.26, 0.24) * r, Color("#161922"))
	draw_arc(Vector2(0.88, -0.45) * r, r * 0.28, -PI * 0.15, PI * 0.75, 12, _c(BONE), r * 0.09, true)
	_edge([Vector2(-0.9, -1.0), Vector2(0.0, -1.22), Vector2(0.8, -1.0)], Color(Ink.VERMILION, 0.4), r, w)
	_eye(Vector2(0.62, -0.88) * r, r * 0.09, Ink.EMBER)


## Chōchin-obake: a torn paper lantern burning from inside, one huge eye
## and a long tongue, floating.
func _draw_bomber(r: float) -> void:
	var c := Vector2(0, -1.3) * r
	var flicker := 0.8 + 0.2 * sin(_time * 8.0) * sin(_time * 2.9)
	if not ghost:
		Ink.glow(self, c, r * 2.2, Ink.FIRE, flicker)
	var tongue := sin(_time * 3.0) * r * 0.08
	draw_colored_polygon(PackedVector2Array([c + Vector2(-0.08, 0.45) * r, c + Vector2(0.14, 0.45) * r, c + Vector2(0.06, 1.15) * r + Vector2(tongue, 0)]), _c(Ink.VERMILION))
	_oval(c, Vector2(0.62, 0.78) * r, Color("#c8642c"))
	_oval(c + Vector2(0.05, 0.05) * r, Vector2(0.45, 0.6) * r, Color(Ink.LANTERN, 0.55 * flicker))
	for y in [-0.45, -0.18, 0.1, 0.38]:
		var half := 0.62 * sqrt(maxf(0.0, 1.0 - pow(y / 0.78, 2)))
		draw_line(c + Vector2(-half, y) * r, c + Vector2(half, y) * r, _c(Color(BODY, 0.55)), maxf(1.5, r * 0.035), true)
	draw_rect(Rect2(c + Vector2(-0.34, -0.92) * r, Vector2(0.68, 0.18) * r), _c(BODY))
	draw_rect(Rect2(c + Vector2(-0.34, 0.72) * r, Vector2(0.68, 0.16) * r), _c(BODY))
	_oval(c + Vector2(0.1, -0.12) * r, Vector2(0.24, 0.19) * r, BONE)
	draw_circle(c + Vector2(0.17, -0.12) * r, r * 0.1, _c(Ink.VERMILION))
	draw_circle(c + Vector2(0.17, -0.12) * r, r * 0.04, _c(BODY))
	draw_line(c + Vector2(-0.25, 0.3) * r, c + Vector2(0.35, 0.36) * r, _c(BODY), r * 0.06, true)


func _label(text: String, text_color: Color) -> void:
	var font := Ink.title_font()
	var font_size := int(radius * 0.85)
	Ink.text_halo(self, font, Vector2(-radius * 2.0, -radius * 2.55), text, radius * 4.0, font_size, text_color)


## Small flame with the turns left, beside the head.
func _draw_burn() -> void:
	var c := Vector2(radius * 0.85, -radius * 1.9)
	var r := radius * 0.32
	var flick := sin(_time * 8.0) * r * 0.1
	Ink.glow(self, c, r * 2.5, BURN, 0.8)
	var flame := PackedVector2Array([c + Vector2(-r * 0.75, r * 0.6), c + Vector2(-r * 0.6, -r * 0.1), c + Vector2(flick, -r * 1.2), c + Vector2(r * 0.6, -r * 0.1), c + Vector2(r * 0.75, r * 0.6)])
	draw_colored_polygon(flame, BURN)
	var font := ThemeDB.fallback_font
	var font_size := int(r * 1.4)
	Ink.text_halo(self, font, c + Vector2(-r, font_size * 0.4), str(burn), r * 2.0, font_size, Ink.TEXT)


func is_moving() -> bool:
	return _tween != null and _tween.is_running()


## Walks through `points` one tile at a time with a little hop each step;
## await it to wait for arrival.
func walk(points: Array[Vector2]) -> void:
	stop()
	if points.is_empty():
		return
	_tween = create_tween()
	for point in points:
		if absf(point.x - position.x) > 1.0:
			facing = signf(point.x - position.x)
		_tween.tween_property(self, "position", point, STEP_TIME)
		_tween.parallel().tween_method(_set_hop, 0.0, 1.0, STEP_TIME)
	await _tween.finished
	_hop = 0.0


func _set_hop(t: float) -> void:
	_hop = sin(t * PI) * 0.6


## Jumps to the end of the current walk (still emits `finished`).
func stop() -> void:
	if is_moving():
		_tween.custom_step(1000.0)
	_tween = null
	_hop = 0.0


## Flinch: a quick shake and a vermilion flash; fades out when beaten.
func hit() -> void:
	_shake = 1.0
	var t := create_tween()
	t.tween_property(self, "modulate", Color(1.8, 0.7, 0.6), 0.06)
	t.parallel().tween_property(self, "_shake", 0.0, 0.35)
	t.tween_property(self, "modulate", Color(1, 1, 1, 0.3 if max_hp > 0 and hp <= 0 else 1.0), 0.3)
