class_name Pawn
extends Node2D
## A unit on the board: a coloured shape with a health bar under it.
## Display only: it walks to the positions it is given, the combat state
## decides where it is.

enum Shape { CIRCLE, DIAMOND, TRIANGLE, SQUARE, OCTAGON }

const SHAPE_NAMES := {&"circle": Shape.CIRCLE, &"diamond": Shape.DIAMOND, &"triangle": Shape.TRIANGLE, &"square": Shape.SQUARE, &"octagon": Shape.OCTAGON}

const STEP_TIME := 0.12
const HP_BACK := Color(0, 0, 0, 0.55)
const HP_FILL := Color("#7ed37b")
const HP_LOSS := Color("#ff5a4a")
const SAFE := Color("#7ed37b")
const BURN := Color("#ff8a3d")

@export var color := Color("#f2c14e")
@export var shape := Shape.CIRCLE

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


func _draw() -> void:
	var body := Color(color, 0.5) if ghost else color
	var outline := Color(color.darkened(0.45), body.a)
	var line := maxf(2.0, radius * 0.12)
	match shape:
		Shape.CIRCLE:
			draw_circle(Vector2.ZERO, radius, body)
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, outline, line, true)
		_:
			var points := _polygon()
			draw_colored_polygon(points, body)
			points.append(points[0])
			draw_polyline(points, outline, line, true)
	if burn > 0 and not ghost:
		_draw_burn()
	if ghost and preview_damage >= 0 and max_hp == 0:
		_label("-%d" % preview_damage if preview_damage > 0 else "Safe", HP_LOSS if preview_damage > 0 else SAFE)
	if max_hp > 0 and not ghost:
		var bar := Rect2(Vector2(-radius, radius * 1.2), Vector2(radius * 2.0, maxf(4.0, radius * 0.22)))
		var after := maxi(0, hp - preview_damage)
		draw_rect(bar, HP_BACK)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(after) / max_hp, 0.0, 1.0), bar.size.y)), HP_FILL)
		if preview_damage > 0:
			var from := bar.size.x * float(after) / max_hp
			var to := bar.size.x * clampf(float(hp) / max_hp, 0.0, 1.0)
			draw_rect(Rect2(bar.position + Vector2(from, 0), Vector2(to - from, bar.size.y)), HP_LOSS)
			_label("KO" if after == 0 else "-%d" % preview_damage, HP_LOSS)


## Corners of the non-round shapes, sized to look as big as the circle.
func _polygon() -> PackedVector2Array:
	var points := PackedVector2Array()
	match shape:
		Shape.DIAMOND:
			var r := radius * 1.1
			points = PackedVector2Array([Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)])
		Shape.TRIANGLE:
			var r := radius * 1.2
			for i in 3:
				points.append(Vector2.from_angle(-PI / 2.0 + i * TAU / 3.0) * r + Vector2(0, r * 0.15))
		Shape.SQUARE:
			var r := radius * 0.85
			points = PackedVector2Array([Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)])
		Shape.OCTAGON:
			for i in 8:
				points.append(Vector2.from_angle(PI / 8.0 + i * TAU / 8.0) * radius)
	return points


func _label(text: String, text_color: Color) -> void:
	var font := ThemeDB.fallback_font
	var font_size := int(radius * 1.1)
	var at := Vector2(-radius * 2.0, -radius * 1.2)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, radius * 4.0, font_size, int(radius * 0.18), Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, radius * 4.0, font_size, text_color)


## Small flame with the turns left, at the top right of the unit.
func _draw_burn() -> void:
	var c := Vector2(radius * 1.0, -radius * 0.9)
	var r := radius * 0.6
	draw_circle(c, r, BURN.darkened(0.55))
	draw_arc(c, r, 0.0, TAU, 24, BURN, maxf(2.0, r * 0.15), true)
	var flame := PackedVector2Array([Vector2(-r * 0.6, r * 0.6), Vector2(0, -r * 0.85), Vector2(r * 0.6, r * 0.6)])
	draw_colored_polygon(PackedVector2Array([c + flame[0], c + flame[1], c + flame[2]]), BURN)
	var font := ThemeDB.fallback_font
	var font_size := int(r * 1.3)
	draw_string_outline(font, c + Vector2(-r, font_size * 0.45), str(burn), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, font_size, int(r * 0.25), Color.BLACK)
	draw_string(font, c + Vector2(-r, font_size * 0.45), str(burn), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, font_size, Color.WHITE)


func is_moving() -> bool:
	return _tween != null and _tween.is_running()


## Walks through `points` one tile at a time; await it to wait for arrival.
func walk(points: Array[Vector2]) -> void:
	stop()
	if points.is_empty():
		return
	_tween = create_tween()
	for point in points:
		_tween.tween_property(self, "position", point, STEP_TIME)
	await _tween.finished


## Jumps to the end of the current walk (still emits `finished`).
func stop() -> void:
	if is_moving():
		_tween.custom_step(1000.0)
	_tween = null


func hit() -> void:
	var t := create_tween()
	t.tween_property(self, "modulate", Color(1.0, 0.35, 0.3), 0.08)
	t.tween_property(self, "modulate", Color.WHITE, 0.25)
