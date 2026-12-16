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
const FIRE_FILL := Color(0.95, 0.35, 0.12, 0.55)
const FIRE_FLAME := Color("#ffb347")
const FIRE_CORE := Color("#ff5a1f")
const WATER_FILL := Color(0.25, 0.55, 0.95, 0.35)
const WATER_LINE := Color("#8cc8ff")
const STEAM_FILL := Color(0.88, 0.9, 0.95, 0.5)
const STEAM_PUFF := Color(0.96, 0.97, 1.0, 0.75)
const TURNS_TEXT := Color("#f4f1e8")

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
## Targeted by an attack landing one enemy turn later (a bomb in flight).
var danger_later := false:
	set(value):
		danger_later = value
		queue_redraw()
var selected := false:
	set(value):
		selected = value
		queue_redraw()
## Tile left on the ground: &"fire", &"water" (puddle), &"steam" or &"".
var ground: StringName = &"":
	set(value):
		ground = value
		queue_redraw()
## Turns before the ground tile fades (shown in a corner).
var ground_turns := 0:
	set(value):
		ground_turns = value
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
	_draw_ground(rect)
	if reachable:
		draw_rect(rect, REACHABLE)
	if in_range:
		draw_rect(rect, IN_RANGE)
	if danger_later and not danger:
		_draw_danger_later(rect)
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


## Faint red with a thin border and a "2" (turns before it lands):
## clearly weaker than the striped "next turn" danger.
func _draw_danger_later(rect: Rect2) -> void:
	var w := rect.size.x
	draw_rect(rect, Color(DANGER_FILL, 0.16))
	draw_rect(rect.grow(-w * 0.06), Color(DANGER_LINE, 0.7), false, maxf(2.0, w * 0.025))
	var font := ThemeDB.fallback_font
	var font_size := int(w * 0.24)
	var at := rect.position + Vector2(w * 0.72, w * 0.08 + font_size * 0.8)
	draw_string_outline(font, at, "2", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, int(w * 0.04), Color.BLACK)
	draw_string(font, at, "2", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, DANGER_LINE)


## Fire: orange tile with three flames. Puddle: blue tile with ripples.
## Steam: pale cloud of puffs. A small number says how many turns are left.
func _draw_ground(rect: Rect2) -> void:
	if ground == &"":
		return
	var w := rect.size.x
	var c := rect.get_center()
	match ground:
		&"fire":
			draw_rect(rect, FIRE_FILL)
			for i in 3:
				var x := c.x + (i - 1) * w * 0.22
				var h := w * (0.34 if i == 1 else 0.24)
				var base_y := c.y + w * 0.2
				var flame := PackedVector2Array([Vector2(x - w * 0.09, base_y), Vector2(x, base_y - h), Vector2(x + w * 0.09, base_y)])
				draw_colored_polygon(flame, FIRE_FLAME)
				var core := PackedVector2Array([Vector2(x - w * 0.045, base_y), Vector2(x, base_y - h * 0.55), Vector2(x + w * 0.045, base_y)])
				draw_colored_polygon(core, FIRE_CORE)
		&"water":
			draw_rect(rect, WATER_FILL)
			var line := maxf(2.0, w * 0.03)
			for i in 2:
				var r := w * (0.18 + i * 0.12)
				draw_arc(c, r, PI * 0.15, PI * 0.85, 16, WATER_LINE, line, true)
				draw_arc(c, r, PI * 1.15, PI * 1.85, 16, WATER_LINE, line, true)
		&"steam":
			draw_rect(rect, STEAM_FILL)
			for p in [Vector2(-0.18, 0.05), Vector2(0.0, -0.08), Vector2(0.18, 0.05), Vector2(-0.08, 0.16), Vector2(0.1, 0.16)]:
				draw_circle(c + p * w, w * 0.13, STEAM_PUFF)
	if ground_turns > 0:
		var font := ThemeDB.fallback_font
		var font_size := int(w * 0.2)
		var at := rect.position + Vector2(w * 0.06, w * 0.06 + font_size * 0.8)
		draw_string_outline(font, at, str(ground_turns), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, int(w * 0.04), Color.BLACK)
		draw_string(font, at, str(ground_turns), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, TURNS_TEXT)
