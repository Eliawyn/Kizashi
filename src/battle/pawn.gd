class_name Pawn
extends Node2D
## A unit on the board: a coloured shape with a health bar under it.
## Display only: it walks to the positions it is given, the combat state
## decides where it is.

enum Shape { CIRCLE, DIAMOND }

const STEP_TIME := 0.12
const HP_BACK := Color(0, 0, 0, 0.55)
const HP_FILL := Color("#7ed37b")
const HP_LOSS := Color("#ff5a4a")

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
## Draws only the outline-free body, semi-transparent (drag preview).
var ghost := false:
	set(value):
		ghost = value
		modulate.a = 0.5 if value else 1.0
		queue_redraw()

var _tween: Tween


func _draw() -> void:
	var outline := color.darkened(0.45)
	var line := maxf(2.0, radius * 0.12)
	match shape:
		Shape.CIRCLE:
			draw_circle(Vector2.ZERO, radius, color)
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, outline, line, true)
		Shape.DIAMOND:
			var r := radius * 1.1
			var points := PackedVector2Array([Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)])
			draw_colored_polygon(points, color)
			points.append(points[0])
			draw_polyline(points, outline, line, true)
	if max_hp > 0 and not ghost:
		var bar := Rect2(Vector2(-radius, radius * 1.2), Vector2(radius * 2.0, maxf(4.0, radius * 0.22)))
		var after := maxi(0, hp - preview_damage)
		draw_rect(bar, HP_BACK)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(after) / max_hp, 0.0, 1.0), bar.size.y)), HP_FILL)
		if preview_damage > 0:
			var from := bar.size.x * float(after) / max_hp
			var to := bar.size.x * clampf(float(hp) / max_hp, 0.0, 1.0)
			draw_rect(Rect2(bar.position + Vector2(from, 0), Vector2(to - from, bar.size.y)), HP_LOSS)
			var text := "KO" if after == 0 else "-%d" % preview_damage
			var font := ThemeDB.fallback_font
			var font_size := int(radius * 1.1)
			var at := Vector2(-radius * 2.0, -radius * 1.2)
			draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, radius * 4.0, font_size, int(radius * 0.18), Color.BLACK)
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, radius * 4.0, font_size, HP_LOSS)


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
