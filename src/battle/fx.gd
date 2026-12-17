class_name Fx
extends Node2D
## Short-lived effects drawn on the board: a number that floats up and
## fades ("-2"), and a glowing bolt that flies from a caster to its target.
## Each one frees itself when done.

enum Kind { TEXT, BOLT }

var kind := Kind.TEXT
var text := ""
var color := Ink.TEXT
var font_size := 40
var from := Vector2.ZERO
var to := Vector2.ZERO
var radius := 8.0
var t := 0.0:
	set(value):
		t = value
		queue_redraw()


## "-2" rising from `at` (board coordinates) and fading.
static func float_text(parent: Node, at: Vector2, p_text: String, p_color: Color, size: int) -> void:
	var fx := Fx.new()
	fx.kind = Kind.TEXT
	fx.text = p_text
	fx.color = p_color
	fx.font_size = size
	fx.position = at
	parent.add_child(fx)
	var tween := fx.create_tween()
	tween.tween_property(fx, "t", 1.0, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_callback(fx.queue_free)


## A drop of ink flying on a low arc; await it to wait for the impact.
static func bolt(parent: Node, p_from: Vector2, p_to: Vector2, p_color: Color, p_radius: float, duration := 0.22) -> void:
	var fx := Fx.new()
	fx.kind = Kind.BOLT
	fx.from = p_from
	fx.to = p_to
	fx.color = p_color
	fx.radius = p_radius
	parent.add_child(fx)
	var tween := fx.create_tween()
	tween.tween_property(fx, "t", 1.0, duration).set_trans(Tween.TRANS_SINE)
	await tween.finished
	fx.queue_free()


func _point(k: float) -> Vector2:
	var lift := minf(from.distance_to(to) * 0.3, 160.0)
	return from.lerp(to, k) + Vector2(0, -sin(k * PI) * lift)


func _draw() -> void:
	match kind:
		Kind.TEXT:
			var font := Ink.title_font()
			var at := Vector2(-200, -t * font_size * 1.6)
			var a := 1.0 - maxf(0.0, t - 0.5) * 2.0
			var pop := 1.0 + (1.0 - minf(t * 5.0, 1.0)) * 0.4
			var fs := int(font_size * pop)
			draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 400, fs, maxi(3, fs / 5), Color(Ink.SHADOW, a * 0.9))
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 400, fs, Color(color, a))
		Kind.BOLT:
			Ink.glow(self, _point(t), radius * 5.0, color, 1.2)
			for i in 8:
				var k := maxf(0.0, t - i * 0.04)
				draw_circle(_point(k), radius * (1.0 - i * 0.11), Color(color, 1.0 - i * 0.12))
			draw_circle(_point(t), radius * 0.5, Color(1.0, 0.95, 0.85))
