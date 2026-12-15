class_name Tile
extends Control
## One grid cell, drawn as a coloured square. Display only: the board sets
## its cell, look and selection; input is handled by the board.

enum Look { FLOOR, OBSTACLE }

const FLOOR_A := Color("#2e3445")
const FLOOR_B := Color("#343b4e")
const OBSTACLE := Color("#6b5847")
const SELECTED_OUTLINE := Color("#f4f1e8")

var cell := Vector2i.ZERO:
	set(value):
		cell = value
		queue_redraw()
var look := Look.FLOOR:
	set(value):
		look = value
		queue_redraw()
var selected := false:
	set(value):
		selected = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var gap := size.x * 0.04
	var rect := Rect2(Vector2(gap, gap), size - Vector2(gap, gap) * 2.0)
	var color := OBSTACLE if look == Look.OBSTACLE else (FLOOR_A if (cell.x + cell.y) % 2 == 0 else FLOOR_B)
	draw_rect(rect, color)
	if selected:
		draw_rect(rect, SELECTED_OUTLINE, false, maxf(2.0, size.x * 0.05))
