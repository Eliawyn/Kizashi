class_name Tile
extends Control
## One grid cell, drawn as a coloured square with overlays. Display only:
## the board sets its flags; input is handled by the board.

enum Look { FLOOR, OBSTACLE }

const FLOOR_A := Color("#2e3445")
const FLOOR_B := Color("#343b4e")
const OBSTACLE := Color("#6b5847")
const REACHABLE := Color(0.36, 0.62, 0.95, 0.35)
const DANGER_FILL := Color(0.86, 0.22, 0.2, 0.28)
const DANGER_LINE := Color(0.95, 0.3, 0.26, 0.9)
const PATH_DOT := Color("#9cc3ff")
const IN_RANGE := Color(0.62, 0.48, 0.95, 0.32)
const IN_AREA := Color(1.0, 0.62, 0.2, 0.6)
const AREA_LINE := Color(1.0, 0.78, 0.4, 0.95)
const TARGET_OUTLINE := Color("#f4f1e8")
const FLASH := Color(1.0, 0.55, 0.4)

var cell := Vector2i.ZERO:
	set(value):
		cell = value
		queue_redraw()
var look := Look.FLOOR:
	set(value):
		look = value
		queue_redraw()
## Where the dragged unit could go.
var reachable := false:
	set(value):
		reachable = value
		queue_redraw()
## On the previewed path.
var on_path := false:
	set(value):
		on_path = value
		queue_redraw()
## Can be targeted by the spell being dragged.
var in_range := false:
	set(value):
		in_range = value
		queue_redraw()
## Would be hit by the spell being dragged.
var in_area := false:
	set(value):
		in_area = value
		queue_redraw()
## Targeted by an announced enemy attack.
var danger := false:
	set(value):
		danger = value
		queue_redraw()
var selected := false:
	set(value):
		selected = value
		queue_redraw()
## 1 right when an attack lands here, fading to 0.
var flash_amount := 0.0:
	set(value):
		flash_amount = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func flash() -> void:
	flash_amount = 1.0
	create_tween().tween_property(self, "flash_amount", 0.0, 0.45)


func _draw() -> void:
	var gap := size.x * 0.04
	var rect := Rect2(Vector2(gap, gap), size - Vector2(gap, gap) * 2.0)
	var base := OBSTACLE if look == Look.OBSTACLE else (FLOOR_A if (cell.x + cell.y) % 2 == 0 else FLOOR_B)
	draw_rect(rect, base)
	if reachable:
		draw_rect(rect, REACHABLE)
	if in_range:
		draw_rect(rect, IN_RANGE)
	if danger:
		_draw_danger(rect)
	if in_area:
		draw_rect(rect, IN_AREA)
		draw_rect(rect, AREA_LINE, false, maxf(3.0, size.x * 0.05))
	if on_path:
		draw_circle(size / 2.0, size.x * 0.09, PATH_DOT)
	if selected:
		draw_rect(rect, TARGET_OUTLINE, false, maxf(2.0, size.x * 0.05))
	if flash_amount > 0.0:
		draw_rect(rect, Color(FLASH, flash_amount * 0.8))


## Red tint, diagonal hazard stripes and a thick border: readable at a glance
## and distinct from the blue movement highlight.
func _draw_danger(rect: Rect2) -> void:
	draw_rect(rect, DANGER_FILL)
	var w := rect.size.x
	var spacing := w / 4.0
	var width := maxf(2.0, w * 0.05)
	var t := spacing / 2.0
	while t < w * 2.0:
		# Segment of the line x + y = t inside the square.
		var a := Vector2(minf(t, w), maxf(0.0, t - w))
		var b := Vector2(maxf(0.0, t - w), minf(t, w))
		draw_line(rect.position + a, rect.position + b, DANGER_LINE, width, true)
		t += spacing
	draw_rect(rect, DANGER_LINE, false, maxf(3.0, w * 0.06))
