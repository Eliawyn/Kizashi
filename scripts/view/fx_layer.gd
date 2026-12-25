extends Node2D
## Effets brefs au-dessus des unités : projectiles, éclaboussures d'encre, chiffres.

const Palette := preload("res://scripts/view/palette.gd")
const Ink := preload("res://scripts/view/ink.gd")
const Fonts := preload("res://scripts/ui/ui_theme.gd")

var _items: Array[Dictionary] = []


func _process(delta: float) -> void:
	if _items.is_empty():
		return
	for item: Dictionary in _items:
		item["age"] = float(item["age"]) + delta / float(item["life"])
	_items = _items.filter(func(item: Dictionary) -> bool: return float(item["age"]) < 1.0)
	queue_redraw()


func clear() -> void:
	_items.clear()
	queue_redraw()


func add(kind: StringName, at: Vector2, life: float, extra: Dictionary = {}) -> void:
	var item: Dictionary = {"kind": kind, "at": at, "life": maxf(life, 0.01), "age": 0.0}
	item.merge(extra)
	_items.append(item)
	queue_redraw()


func _draw() -> void:
	for item: Dictionary in _items:
		var t: float = item["age"]
		var at: Vector2 = item["at"]
		match item["kind"]:
			&"bolt":
				_bolt(at, item["to"], t, item["color"])
			&"splash":
				_splash(at, t, item["color"], item["seed"])
			&"number":
				var rise: Vector2 = at + Vector2(0, -34.0 * sqrt(t))
				var color: Color = item["color"]
				var alpha: float = 1.0 - smoothstep(0.6, 1.0, t)
				draw_string_outline(Fonts.display_font(), rise - Vector2(60, 0), item["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, 46, 14, Color(Palette.PAPER, alpha))
				draw_string(Fonts.display_font(), rise - Vector2(60, 0), item["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, 46, Color(color, alpha))


func _bolt(from: Vector2, to: Vector2, t: float, color: Color) -> void:
	var head: Vector2 = from.lerp(to, t)
	var tail: Vector2 = from.lerp(to, maxf(0.0, t - 0.28))
	draw_line(tail, head, Color(color, 0.4), 13.0, true)
	draw_line(tail.lerp(head, 0.4), head, color, 7.0, true)
	draw_circle(head, 8.0, color.lightened(0.35), true, -1.0, true)


func _splash(at: Vector2, t: float, color: Color, seed_value: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var fade: Color = Color(color, 0.85 * (1.0 - t))
	for i: int in range(12):
		var dir: Vector2 = Vector2.from_angle(rng.randf() * TAU) * Vector2(1.0, 0.7)
		var reach: float = rng.randf_range(14, 52) * sqrt(t)
		draw_circle(at + dir * reach, rng.randf_range(2.0, 6.5) * (1.0 - t * 0.6), fade, true, -1.0, true)
