class_name Night
extends Control
## The backdrop: a night sky over an abandoned shrine. A pale moon behind
## drifting mist, a far ridge and a torii at the horizon, spirit motes
## rising, and a dark vignette. Everything else is drawn on top of it.

## Screen y (local) of the horizon, where the ridge and torii stand.
@export var horizon := 700.0:
	set(value):
		horizon = value
		queue_redraw()
@export var show_torii := true
@export var show_moon := true
## Mirror the torii in still water below the horizon.
@export var reflect := false
## Size of the torii, as a share of the width.
@export var torii_scale := 0.26

var _time := 0.0
var _motes: Array[Vector3] = [] # x, y phase, speed


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 26:
		_motes.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.4, 1.0)))


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var top := Color("#06070b")
	var glow := Color("#1d2533")
	var bottom := Color("#07080c")
	# Sky: dark at the top, a faint cold glow at the horizon, dark below.
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, horizon), Vector2(0, horizon)]), PackedColorArray([top, top, glow, glow]))
	draw_polygon(PackedVector2Array([Vector2(0, horizon), Vector2(w, horizon), Vector2(w, h), Vector2(0, h)]), PackedColorArray([glow, glow, bottom, bottom]))
	# Moon with a halo, high on one side.
	var moon := Vector2(w * 0.8, horizon * 0.3)
	if show_moon:
		_draw_moon(moon, w)
	_draw_ridge(w, h)
	if show_torii:
		_draw_torii(Vector2(w * 0.5, horizon + w * 0.01), w * torii_scale, 1.0)
		if reflect:
			_draw_reflection(w * torii_scale)
	_draw_mist_and_motes(w, h)


func _draw_moon(moon: Vector2, w: float) -> void:
	Ink.glow(self, moon, w * 0.26, Color("#9fb3c8"), 0.6)
	draw_circle(moon, w * 0.075, Color("#dcdccd"))
	for spot in [Vector2(-0.025, -0.015), Vector2(0.02, 0.022), Vector2(0.03, -0.03)]:
		draw_circle(moon + spot * w, w * 0.012, Color("#cfd0c2"))



func _draw_ridge(w: float, h: float) -> void:
	var ridge := PackedVector2Array([Vector2(0, h), Vector2(0, horizon)])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var x := 0.0
	while x <= w:
		ridge.append(Vector2(x, horizon - rng.randf_range(0.0, w * 0.05) - sin(x / w * 3.0) * w * 0.03))
		x += w * 0.035
	ridge.append(Vector2(w, horizon))
	ridge.append(Vector2(w, h))
	draw_colored_polygon(ridge, Color("#0d1118"))


func _draw_mist_and_motes(w: float, h: float) -> void:
	# Mist bands drifting across the horizon.
	for i in 5:
		var y := horizon - w * 0.08 + i * w * 0.05
		var drift := sin(_time * 0.12 + i * 1.7) * w * 0.15
		Ink.ellipse(self, Vector2(w * 0.5 + drift, y), Vector2(w * (0.7 + i * 0.08), w * 0.035), Color("#8a9bb0", 0.035 + 0.01 * i))
	# Spirit motes rising slowly, flickering.
	for m in _motes:
		var p := Vector2(m.x * w + sin(_time * 0.5 + m.y * 9.0) * w * 0.02, fmod(m.y * h - _time * 18.0 * m.z, h))
		if p.y < 0.0:
			p.y += h
		var a := 0.25 + 0.25 * sin(_time * 2.0 + m.y * 20.0)
		var col := Ink.SPIRIT if m.z > 0.7 else Ink.LANTERN
		draw_circle(p, 6.0 * m.z, Color(col, a * 0.15))
		draw_circle(p, 2.2 * m.z, Color(col, a))
	# Vignette.
	var edge := w * 0.22
	for i in 10:
		var inset := edge * i / 10.0
		draw_rect(Rect2(Vector2(inset, inset), size - Vector2(inset, inset) * 2.0), Color(0, 0, 0, 0.05), false, edge / 10.0)


## A weathered torii seen far off: dark lacquer red, faintly lit.
## The torii upside down in dark water, faint and rippling.
func _draw_reflection(s: float) -> void:
	var base := Vector2(size.x * 0.5, horizon + size.x * 0.01)
	draw_set_transform(Vector2(sin(_time * 0.8) * 3.0, base.y * 2.0), 0.0, Vector2(1.0, -1.0))
	_draw_torii(base, s, 0.12)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in 8:
		var y := horizon + s * 0.08 + i * s * 0.09
		var drift := sin(_time * 0.6 + i) * s * 0.05
		draw_line(Vector2(size.x * 0.5 - s * 0.5 + drift, y), Vector2(size.x * 0.5 + s * 0.5 + drift, y), Color(Ink.BG, 0.5), 3.0)


func _draw_torii(base: Vector2, s: float, alpha: float) -> void:
	var red := Color("#4a1a16", alpha)
	var lit := Color("#7a2a1f", alpha)
	var pillar := s * 0.07
	var height := s * 0.75
	for side: float in [-1.0, 1.0]:
		var px := base.x + side * s * 0.3
		draw_colored_polygon(PackedVector2Array([Vector2(px - pillar * 0.6, base.y), Vector2(px + pillar * 0.6, base.y), Vector2(px + pillar * 0.45, base.y - height), Vector2(px - pillar * 0.45, base.y - height)]), red)
	var nuki := base.y - height * 0.72
	draw_rect(Rect2(Vector2(base.x - s * 0.42, nuki), Vector2(s * 0.84, s * 0.05)), red)
	var kasagi := base.y - height
	draw_colored_polygon(PackedVector2Array([Vector2(base.x - s * 0.56, kasagi - s * 0.02), Vector2(base.x + s * 0.56, kasagi - s * 0.02), Vector2(base.x + s * 0.5, kasagi + s * 0.07), Vector2(base.x - s * 0.5, kasagi + s * 0.07)]), red)
	draw_colored_polygon(PackedVector2Array([Vector2(base.x - s * 0.6, kasagi - s * 0.09), Vector2(base.x + s * 0.6, kasagi - s * 0.09), Vector2(base.x + s * 0.54, kasagi - s * 0.01), Vector2(base.x - s * 0.54, kasagi - s * 0.01)]), lit)
	draw_rect(Rect2(Vector2(base.x - s * 0.04, kasagi + s * 0.07), Vector2(s * 0.08, nuki - kasagi - s * 0.07)), red)
