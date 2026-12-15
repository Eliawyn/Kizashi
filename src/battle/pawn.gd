class_name Pawn
extends Node2D
## A unit on the board, drawn as a coloured circle. Display only: it walks
## to the positions it is given, the game state decides where it is.

const STEP_TIME := 0.12

@export var color := Color("#f2c14e")

var radius := 20.0:
	set(value):
		radius = value
		queue_redraw()

var _tween: Tween


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, color)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, color.darkened(0.45), maxf(2.0, radius * 0.12), true)


func is_moving() -> bool:
	return _tween != null and _tween.is_running()


## Walks through `points` one tile at a time.
func walk(points: Array[Vector2]) -> void:
	stop()
	_tween = create_tween()
	for point in points:
		_tween.tween_property(self, "position", point, STEP_TIME)


func stop() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
