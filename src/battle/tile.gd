class_name Tile
extends Control
## One grid cell, drawn as a dark stone slab with overlays.
## Display only: the board sets its shape (quad) and flags; input is
## handled by the board.
##
## Flat marks (seals, ripples, outlines) are drawn in "slab space" (the
## slab mapped to -0.5..0.5); upright things (flames, steam, lanterns,
## numbers) stand at the slab's centre.

enum Look { FLOOR, OBSTACLE }

const REACHABLE := Color(0.53, 0.81, 0.86, 0.2)
const REACH_LINE := Color(0.53, 0.81, 0.86, 0.55)
const DANGER_FILL := Color(0.9, 0.26, 0.18, 0.2)
const IN_RANGE := Color(0.92, 0.89, 0.82, 0.07)
const IN_AREA := Color(0.88, 0.68, 0.31, 0.32)
const AREA_LINE := Ink.GOLD
const TARGET_OUTLINE := Ink.TEXT

## Corners on screen, local to this control: back-left, back-right,
## front-right, front-left.
var quad := PackedVector2Array():
	set(value):
		quad = value
		queue_redraw()
## Tile width on screen around its centre.
var unit := 100.0
## Height of the slab's front face.
var thickness := 20.0
## 0..1: lower values fade the slab toward the background (1 = none).
var depth := 1.0
## 0..1 warm light from the player's lantern.
var light := 0.0:
	set(value):
		light = value
		queue_redraw()

var cell := Vector2i.ZERO:
	set(value):
		cell = value
		queue_redraw()
var look := Look.FLOOR:
	set(value):
		look = value
		queue_redraw()
## Obstacle drawn as a stone lantern (a lone rock) rather than a boulder.
var lantern := false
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

var _time := randf() * 10.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Fire flickers, omens pulse, lanterns glow: only those tiles redraw
## every frame.
func _process(delta: float) -> void:
	_time += delta
	if ground != &"" or danger or danger_later or look == Look.OBSTACLE:
		queue_redraw()


func flash() -> void:
	flash_amount = 1.0
	create_tween().tween_property(self, "flash_amount", 0.0, 0.5)


func _center() -> Vector2:
	return (quad[0] + quad[1] + quad[2] + quad[3]) / 4.0


## Draws in "slab space": (0, 0) at the centre, x and y from -0.5 to 0.5
## across the slab (approximately: an affine fit of the trapezoid).
func _flat() -> void:
	var c := _center()
	var x_axis := ((quad[1] + quad[2]) - (quad[0] + quad[3])) / 2.0
	var y_axis := ((quad[3] + quad[2]) - (quad[0] + quad[1])) / 2.0
	draw_set_transform_matrix(Transform2D(x_axis, y_axis, c))


func _upright() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	if quad.size() < 4:
		return
	var fog := 1.0 - depth
	var top := Ink.STONE.lerp(Color("#4a3c2c"), light * 0.55).lerp(Ink.BG, fog * 0.45)
	var side := PackedVector2Array([quad[3], quad[2], quad[2] + Vector2(0, thickness), quad[3] + Vector2(0, thickness)])
	draw_colored_polygon(side, Ink.STONE_SIDE.lerp(Ink.BG, fog * 0.3))
	draw_colored_polygon(quad, top)
	# Lit back edge, darker front lip: reads as a raised slab.
	var w := maxf(1.5, unit * 0.012)
	draw_line(quad[0], quad[1], Color(Ink.STONE_EDGE.lerp(Ink.LANTERN, light * 0.5), 0.9 - fog * 0.4), w * 1.5, true)
	draw_line(quad[3], quad[2], Color(Ink.SHADOW, 0.5), w, true)
	_draw_cracks(fog)
	if light > 0.0:
		_flat()
		draw_circle(Vector2.ZERO, 0.45, Color(Ink.LANTERN, 0.05 * light))
		_upright()
	if look == Look.OBSTACLE:
		_draw_obstacle()
	_draw_ground()
	if reachable:
		draw_colored_polygon(quad, REACHABLE)
		_outline(REACH_LINE, w * 1.5, 0.9)
	if in_range:
		draw_colored_polygon(quad, IN_RANGE)
		_flat()
		draw_circle(Vector2.ZERO, 0.04, Color(Ink.TEXT, 0.4))
		_upright()
	if danger_later and not danger:
		_draw_danger_later()
	if danger:
		_draw_danger()
	if in_area:
		draw_colored_polygon(quad, IN_AREA)
		_outline(AREA_LINE, w * 2.5, 0.92, true)
	if on_path:
		_flat()
		draw_circle(Vector2.ZERO, 0.09, Color(Ink.SPIRIT, 0.25))
		draw_circle(Vector2.ZERO, 0.05, Ink.SPIRIT)
		_upright()
	if selected:
		_outline(TARGET_OUTLINE, w * 2.5, 0.9)
	if flash_amount > 0.0:
		draw_colored_polygon(quad, Color(Ink.EMBER, flash_amount * 0.6))


## The slab's outline, shrunk toward the centre by `inset` (1 = edge).
func _outline(color: Color, width: float, inset := 1.0, glowing := false) -> void:
	var c := _center()
	var points := PackedVector2Array()
	for i in 5:
		points.append(c + (quad[i % 4] - c) * inset)
	if glowing:
		Ink.glow_line(self, points, color, width)
	else:
		draw_polyline(points, color, width, true)


## A couple of faint cracks, fixed per tile.
func _draw_cracks(fog: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = cell.x * 31 + cell.y * 17 + 3
	if rng.randf() < 0.45:
		return
	_flat()
	var a := Vector2(rng.randf_range(-0.4, 0.1), rng.randf_range(-0.4, 0.4))
	var b := a + Vector2(rng.randf_range(0.1, 0.25), rng.randf_range(-0.15, 0.15))
	var c := b + Vector2(rng.randf_range(0.05, 0.2), rng.randf_range(-0.2, 0.2))
	draw_polyline(PackedVector2Array([a, b, c]), Color(Ink.SHADOW, 0.35 * (1.0 - fog)), 0.012, true)
	_upright()


## Obstacles: a stone lantern (tōrō) with a live flame when it stands
## alone, a boulder (its shape varies per cell) in the clumps.
func _draw_obstacle() -> void:
	var c := _center()
	var s := unit
	Ink.ellipse(self, c + Vector2(0, s * 0.05), Vector2(s * 0.34, s * 0.1), Color(Ink.SHADOW, 0.55))
	if lantern:
		var stone := Color("#596070")
		var dark := Color("#30353f")
		var base := c + Vector2(0, s * 0.05)
		draw_colored_polygon(PackedVector2Array([base + Vector2(-s * 0.22, 0), base + Vector2(s * 0.22, 0), base + Vector2(s * 0.17, -s * 0.12), base + Vector2(-s * 0.17, -s * 0.12)]), dark)
		draw_rect(Rect2(base + Vector2(-s * 0.06, -s * 0.5), Vector2(s * 0.12, s * 0.38)), stone)
		draw_rect(Rect2(base + Vector2(-s * 0.06, -s * 0.5), Vector2(s * 0.04, s * 0.38)), Color(Ink.TEXT, 0.12))
		var box := Rect2(base + Vector2(-s * 0.15, -s * 0.78), Vector2(s * 0.3, s * 0.28))
		draw_rect(box, dark)
		var flicker := 0.8 + 0.2 * sin(_time * 7.0) * sin(_time * 3.1)
		var window := Rect2(box.position + Vector2(s * 0.07, s * 0.06), Vector2(s * 0.16, s * 0.14))
		Ink.glow(self, window.get_center(), s * 0.9, Ink.LANTERN, flicker)
		draw_rect(window, Color(Ink.LANTERN, flicker))
		draw_colored_polygon(PackedVector2Array([box.position + Vector2(-s * 0.12, 0), box.position + Vector2(box.size.x + s * 0.12, 0), box.position + Vector2(box.size.x * 0.75, -s * 0.16), box.position + Vector2(box.size.x * 0.25, -s * 0.16)]), stone)
		draw_circle(box.position + Vector2(box.size.x / 2.0, -s * 0.19), s * 0.045, stone)
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = cell.x * 73 + cell.y * 151 + 9
		var b := c + Vector2(rng.randf_range(-0.05, 0.05) * s, s * 0.08)
		var tall := rng.randf_range(0.55, 0.8)
		var peak := rng.randf_range(-0.12, 0.12)
		var rock := PackedVector2Array([b + Vector2(-s * 0.4, 0), b + Vector2(-s * 0.37, -s * tall * 0.45), b + Vector2((peak - 0.15) * s, -s * tall * 0.9), b + Vector2(peak * s, -s * tall), b + Vector2((peak + 0.2) * s, -s * tall * 0.75), b + Vector2(s * 0.38, -s * tall * 0.3), b + Vector2(s * 0.41, 0)])
		draw_colored_polygon(rock, Color("#232730"))
		# Lit facet on the upper left, rim along the top.
		draw_colored_polygon(PackedVector2Array([rock[1], rock[2], rock[3], b + Vector2((peak - 0.05) * s, -s * tall * 0.45)]), Color("#363c48"))
		draw_polyline(PackedVector2Array([rock[1], rock[2], rock[3], rock[4]]), Color(Ink.STONE_EDGE, 0.85), maxf(2.0, s * 0.02), true)
		if rng.randf() < 0.5:
			var pebble := b + Vector2(rng.randf_range(0.18, 0.3) * s * (1.0 if rng.randf() < 0.5 else -1.0), s * 0.02)
			Ink.ellipse(self, pebble, Vector2(s * 0.12, s * 0.08), Color("#2c313b"))
		if rng.randf() < 0.2:
			# The shimenawa rope of a sacred stone, with a paper streamer.
			var y := -s * tall * 0.4
			draw_polyline(PackedVector2Array([b + Vector2(-s * 0.37, y + s * 0.04), b + Vector2(0, y), b + Vector2(s * 0.36, y + s * 0.05)]), Color(Ink.TEXT, 0.55), maxf(3.0, s * 0.035), true)
			var paper := b + Vector2(-s * 0.02, y)
			draw_colored_polygon(PackedVector2Array([paper, paper + Vector2(s * 0.06, 0), paper + Vector2(s * 0.02, s * 0.07), paper + Vector2(s * 0.07, s * 0.14), paper + Vector2(s * 0.01, s * 0.14)]), Color(Ink.TEXT, 0.7))


## An omen: a glowing vermilion seal burnt into the slab, pulsing, with
## an eye in the middle. Distinct from the gold spell area.
func _draw_danger() -> void:
	var pulse := 0.65 + 0.35 * sin(_time * 4.0)
	draw_colored_polygon(quad, Color(DANGER_FILL, DANGER_FILL.a * (0.8 + 0.4 * pulse)))
	_outline(Color(Ink.VERMILION, pulse), maxf(2.0, unit * 0.02), 0.84, true)
	_outline(Color(Ink.VERMILION, 0.4 * pulse), maxf(1.0, unit * 0.008), 0.7)
	_flat()
	_draw_eye(Vector2.ZERO, 0.13, Color(Ink.EMBER, 0.95))
	_upright()


## An almond eye with a pupil: the omen's mark (in slab space).
func _draw_eye(c: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		points.append(c + Vector2(lerpf(-r * 1.5, r * 1.5, t), -sin(t * PI) * r * 0.8))
	for i in range(1, 12):
		var t := 1.0 - float(i) / 12.0
		points.append(c + Vector2(lerpf(-r * 1.5, r * 1.5, t), sin(t * PI) * r * 0.8))
	draw_colored_polygon(points, Color(color, 0.18))
	points.append(points[0])
	draw_polyline(points, color, r * 0.18, true)
	draw_circle(c, r * 0.42, color)


## Faint dashed seal with a "2" (turns before it lands): clearly weaker
## than the burning "next turn" omen.
func _draw_danger_later() -> void:
	draw_colored_polygon(quad, Color(DANGER_FILL, 0.07))
	var c := _center()
	var color := Color(Ink.VERMILION, 0.55 + 0.2 * sin(_time * 2.0))
	for i in 4:
		var a := c + (quad[i] - c) * 0.82
		var b := c + (quad[(i + 1) % 4] - c) * 0.82
		var length := a.distance_to(b)
		var dash := unit * 0.07
		var t := 0.0
		while t < length:
			draw_line(a.lerp(b, t / length), a.lerp(b, minf(t + dash, length) / length), color, maxf(2.0, unit * 0.018), true)
			t += dash * 2.0
	var font := Ink.title_font()
	var font_size := int(unit * 0.3)
	Ink.text_halo(self, font, c + Vector2(-unit, font_size * 0.36), "2", unit * 2.0, font_size, color)


## Fire: flickering upright flames with a glow. Puddle: dark water with
## pale ripples on the slab. Steam: drifting pale puffs. A small number
## says how many turns are left.
func _draw_ground() -> void:
	if ground == &"":
		return
	var c := _center()
	var s := unit
	match ground:
		&"fire":
			draw_colored_polygon(quad, Color(Ink.FIRE, 0.16))
			Ink.glow(self, c, s * 0.7, Ink.FIRE, 0.9 + 0.2 * sin(_time * 8.0))
			for i in 3:
				var x := c.x + (i - 1) * s * 0.2
				var flicker := 1.0 + 0.15 * sin(_time * 9.0 + i * 2.1)
				var h := s * (0.42 if i == 1 else 0.28) * flicker
				var sway := sin(_time * 5.0 + i) * s * 0.03
				var base_y := c.y + s * 0.06
				var flame := PackedVector2Array([Vector2(x - s * 0.09, base_y), Vector2(x - s * 0.05, base_y - h * 0.5), Vector2(x + sway, base_y - h), Vector2(x + s * 0.06, base_y - h * 0.45), Vector2(x + s * 0.09, base_y)])
				draw_colored_polygon(flame, Ink.FIRE)
				var core := PackedVector2Array([Vector2(x - s * 0.045, base_y), Vector2(x + sway * 0.6, base_y - h * 0.55), Vector2(x + s * 0.045, base_y)])
				draw_colored_polygon(core, Ink.LANTERN)
		&"water":
			draw_colored_polygon(quad, Color(Ink.WATER, 0.22))
			_flat()
			for i in 2:
				var r := 0.14 + i * 0.12 + fmod(_time * 0.05, 0.12)
				draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(Ink.WATER.lightened(0.4), 0.55 - i * 0.2), 0.018, true)
			_upright()
		&"steam":
			draw_colored_polygon(quad, Color(Ink.STEAM, 0.12))
			var i := 0
			for p in [Vector2(-0.18, 0.0), Vector2(0.0, -0.14), Vector2(0.18, 0.0), Vector2(-0.08, -0.3), Vector2(0.1, -0.32)]:
				var drift := Vector2(sin(_time * 1.3 + i), -fmod(_time * 0.2 + i * 0.3, 0.4)) * s * 0.1
				var a := 0.4 - 0.15 * sin(_time + i)
				draw_circle(c + p * s + drift, s * 0.14, Color(Ink.STEAM, a))
				i += 1
	if ground_turns > 0:
		var font := ThemeDB.fallback_font
		var font_size := int(s * 0.18)
		var at := quad[0].lerp(quad[3], 0.25) + Vector2(s * 0.06, font_size * 0.4)
		draw_string_outline(font, at, str(ground_turns), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, int(s * 0.05), Ink.SHADOW)
		draw_string(font, at, str(ground_turns), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Ink.TEXT)
