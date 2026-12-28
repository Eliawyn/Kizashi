extends RefCounted
## Pictogrammes tracés : chaque information existe par la forme et pas seulement par la couleur.


static func draw(c: CanvasItem, kind: StringName, at: Vector2, r: float, color: Color) -> void:
	var w: float = maxf(1.6, r * 0.28)
	match kind:
		&"tir":
			c.draw_line(at + Vector2(r, -r) * 0.8, at + Vector2(-r, r) * 0.7, color, w, true)
			c.draw_polyline(PackedVector2Array([at + Vector2(-0.85, -0.1) * r, at + Vector2(-0.8, 0.8) * r, at + Vector2(0.1, 0.85) * r]), color, w, true)
		&"pas":
			for side: float in [-1.0, 1.0]:
				var foot: Vector2 = at + Vector2(side * 0.45, side * 0.32) * r
				_oval(c, foot, Vector2(0.3, 0.46) * r, color)
				_oval(c, foot + Vector2(0, -0.68) * r, Vector2(0.22, 0.16) * r, color)
		&"charge":
			for x: float in [-0.75, 0.05]:
				c.draw_polyline(PackedVector2Array([at + Vector2(x, -0.8) * r, at + Vector2(x + 0.75, 0) * r, at + Vector2(x, 0.8) * r]), color, w * 1.25, true)
		&"soin":
			c.draw_line(at + Vector2(0, -0.85) * r, at + Vector2(0, 0.85) * r, color, w * 1.5, true)
			c.draw_line(at + Vector2(-0.85, 0) * r, at + Vector2(0.85, 0) * r, color, w * 1.5, true)
		&"frappe":
			for i: int in range(4):
				var dir: Vector2 = Vector2.from_angle(PI * i / 4.0) * r * (0.95 if i % 2 == 0 else 0.7)
				c.draw_line(at - dir, at + dir, color, w, true)
		&"attente":
			c.draw_circle(at, r * 0.78, color, false, w, true)
			c.draw_polyline(PackedVector2Array([at + Vector2(0, -0.45) * r, at, at + Vector2(0.35, 0.2) * r]), color, w * 0.8, true)
		&"inconnu":
			var hook: PackedVector2Array = PackedVector2Array()
			for i: int in range(9):
				hook.append(at + Vector2(0, -0.38) * r + Vector2.from_angle(PI + PI * 1.35 * i / 8.0) * r * 0.42)
			hook.append(at + Vector2(0, 0.35) * r)
			c.draw_polyline(hook, color, w, true)
			c.draw_circle(at + Vector2(0, 0.8) * r, w * 0.7, color, true, -1.0, true)
		&"pv":
			var heart: PackedVector2Array = PackedVector2Array()
			for i: int in range(24):
				var t: float = TAU * i / 24.0
				heart.append(at + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * r / 17.0)
			_solid(c, heart, color)
		&"pa":
			_solid(c, PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.9, 0), at + Vector2(0, r), at + Vector2(-r * 0.9, 0)]), color)
		&"menace":
			_solid(c, PackedVector2Array([at + Vector2(0, -0.9) * r, at + Vector2(0.95, 0.75) * r, at + Vector2(-0.95, 0.75) * r]), color)
		&"rejouer":
			c.draw_arc(at, r * 0.78, -PI * 0.35, PI * 1.35, 24, color, w, true)
			var tip: Vector2 = at + Vector2.from_angle(-PI * 0.35) * r * 0.78
			c.draw_polyline(PackedVector2Array([tip + Vector2(0.1, -0.6) * r, tip, tip + Vector2(-0.62, 0.08) * r]), color, w, true)
		&"menu":
			for y: float in [-0.6, 0.0, 0.6]:
				c.draw_line(at + Vector2(-0.8, y) * r, at + Vector2(0.8, y) * r, color, w, true)
		&"heroine":
			_solid(c, PackedVector2Array([at + Vector2(-1.1, 0.25) * r, at + Vector2(0, -0.85) * r, at + Vector2(1.1, 0.25) * r]), color)
			c.draw_line(at + Vector2(-0.4, 0.65) * r, at + Vector2(0.4, 0.65) * r, color, w * 1.4, true)
		&"ennemi":
			for side: float in [-1.0, 1.0]:
				_solid(c, PackedVector2Array([at + Vector2(side * 0.15, 0.7) * r, at + Vector2(side * 0.95, -0.85) * r, at + Vector2(side * 0.75, 0.5) * r]), color)
		&"pousse":
			c.draw_line(at + Vector2(-0.8, 0) * r, at + Vector2(0.55, 0) * r, color, w * 1.3, true)
			c.draw_polyline(PackedVector2Array([at + Vector2(0.15, -0.55) * r, at + Vector2(0.8, 0) * r, at + Vector2(0.15, 0.55) * r]), color, w, true)
		&"marque":
			c.draw_circle(at, r * 0.72, color, false, w, true)
			c.draw_line(at + Vector2(0, -0.95) * r, at + Vector2(0, 0.95) * r, color, w, true)
			c.draw_line(at + Vector2(-0.95, 0) * r, at + Vector2(0.95, 0) * r, color, w, true)
		&"abat", &"croix":
			c.draw_line(at + Vector2(0, -0.9) * r, at + Vector2(0, 0.9) * r, color, w * 1.4, true)
			c.draw_line(at + Vector2(-0.9, 0) * r, at + Vector2(0.9, 0) * r, color, w * 1.4, true)
		&"bouclier":
			_solid(c, PackedVector2Array([at + Vector2(0, -0.9) * r, at + Vector2(0.75, -0.45) * r, at + Vector2(0.55, 0.55) * r, at + Vector2(0, 0.9) * r, at + Vector2(-0.55, 0.55) * r, at + Vector2(-0.75, -0.45) * r]), color)
		&"anneau":
			c.draw_circle(at, r * 0.78, color, false, w, true)
			c.draw_circle(at, r * 0.28, color, true, -1.0, true)
		&"eventail":
			c.draw_line(at + Vector2(-0.85, 0) * r, at + Vector2(0.85, 0) * r, color, w * 1.3, true)
			c.draw_circle(at, r * 0.22, color, true, -1.0, true)
		&"scelle":
			c.draw_rect(Rect2(at - Vector2(0.7, 0.15) * r, Vector2(1.4, 1.05) * r), color, false, w)
			c.draw_arc(at + Vector2(0, -0.15) * r, r * 0.42, PI, TAU, 12, color, w, true)


static func _oval(c: CanvasItem, at: Vector2, radius: Vector2, color: Color) -> void:
	var shape: PackedVector2Array = PackedVector2Array()
	for i: int in range(14):
		var t: float = TAU * i / 14.0
		shape.append(at + Vector2(cos(t) * radius.x, sin(t) * radius.y))
	_solid(c, shape, color)


static func _solid(c: CanvasItem, shape: PackedVector2Array, color: Color) -> void:
	c.draw_colored_polygon(shape, color)
	var edge: PackedVector2Array = shape.duplicate()
	edge.append(shape[0])
	c.draw_polyline(edge, color, 1.0, true)
