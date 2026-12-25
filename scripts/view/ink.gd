extends RefCounted
## Boîte à outils de dessin au pinceau, à partir des primitives de CanvasItem.


## Courbe de Catmull-Rom passant par les points de contrôle.
static func smooth(ctrl: PackedVector2Array, closed: bool = true, steps: int = 6) -> PackedVector2Array:
	var n: int = ctrl.size()
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in range(n if closed else n - 1):
		var a: Vector2 = ctrl[posmod(i - 1, n)] if closed else ctrl[maxi(i - 1, 0)]
		var b: Vector2 = ctrl[i]
		var c: Vector2 = ctrl[(i + 1) % n]
		var d: Vector2 = ctrl[(i + 2) % n] if closed else ctrl[mini(i + 2, n - 1)]
		for k: int in range(steps):
			out.append(b.cubic_interpolate(c, a, d, float(k) / steps))
	if not closed:
		out.append(ctrl[n - 1])
	return out


static func pts(flat: Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, flat.size(), 2):
		out.append(Vector2(flat[i], flat[i + 1]))
	return out


static func curve(flat: Array, steps: int = 6) -> PackedVector2Array:
	return smooth(pts(flat), true, steps)


static func arc(flat: Array, steps: int = 6) -> PackedVector2Array:
	return smooth(pts(flat), false, steps)


static func ellipse(center: Vector2, rx: float, ry: float, count: int = 28) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in range(count):
		var t: float = TAU * i / count
		out.append(center + Vector2(cos(t) * rx, sin(t) * ry))
	return out


static func blob(rng: RandomNumberGenerator, center: Vector2, rx: float, ry: float, rough: float,
		count: int = 9) -> PackedVector2Array:
	var ctrl: PackedVector2Array = PackedVector2Array()
	for i: int in range(count):
		var t: float = TAU * i / count
		var k: float = 1.0 + rng.randf_range(-rough, rough)
		ctrl.append(center + Vector2(cos(t) * rx, sin(t) * ry) * k)
	return smooth(ctrl, true, 5)


static func moved(shape: PackedVector2Array, offset: Vector2, scale: float = 1.0,
		angle: float = 0.0) -> PackedVector2Array:
	return Transform2D(angle, Vector2(scale, scale), 0.0, offset) * shape


static func fill(c: CanvasItem, shape: PackedVector2Array, color: Color) -> void:
	if shape.size() < 3 or Geometry2D.triangulate_polygon(shape).is_empty():
		return
	c.draw_colored_polygon(shape, color)


## Remplit `shape` uniquement à l'intérieur de `mask` : ombres et motifs sans débordement.
static func fill_in(c: CanvasItem, mask: PackedVector2Array, shape: PackedVector2Array, color: Color) -> void:
	for part: PackedVector2Array in Geometry2D.intersect_polygons(shape, mask):
		if not Geometry2D.is_polygon_clockwise(part):
			fill(c, part, color)


## Trait de pinceau : épaisseur variable de `w0` à `w1`, pleine au milieu si `belly` > 0.
static func stroke(c: CanvasItem, line: PackedVector2Array, w0: float, w1: float, color: Color,
		belly: float = 0.0) -> void:
	var n: int = line.size()
	if n < 2:
		return
	var left: PackedVector2Array = PackedVector2Array()
	var right: PackedVector2Array = PackedVector2Array()
	for i: int in range(n):
		var t: float = float(i) / (n - 1)
		var dir: Vector2 = (line[mini(i + 1, n - 1)] - line[maxi(i - 1, 0)]).normalized()
		var half: float = maxf(0.05, (lerpf(w0, w1, t) + belly * sin(PI * t)) * 0.5)
		left.append(line[i] + dir.orthogonal() * half)
		right.append(line[i] - dir.orthogonal() * half)
	for i: int in range(n - 1):
		fill(c, PackedVector2Array([left[i], left[i + 1], right[i + 1], right[i]]), color)
		if i > 0:
			c.draw_circle(line[i], left[i].distance_to(right[i]) * 0.5, color)
	c.draw_circle(line[0], w0 * 0.5, color)
	c.draw_circle(line[n - 1], w1 * 0.5, color)


## Contour encré, un peu plus gras en bas qu'en haut comme sous la pression du pinceau.
static func outline(c: CanvasItem, shape: PackedVector2Array, width: float, color: Color) -> void:
	var n: int = shape.size()
	var box: Rect2 = Rect2(shape[0], Vector2.ZERO)
	for p: Vector2 in shape:
		box = box.expand(p)
	for i: int in range(n):
		var a: Vector2 = shape[i]
		var b: Vector2 = shape[(i + 1) % n]
		var t: float = (a.y - box.position.y) / maxf(box.size.y, 1.0)
		var w: float = width * (0.72 + 0.5 * t)
		c.draw_line(a, b, color, w)
		c.draw_circle(a, w * 0.5, color)


static func shape(c: CanvasItem, points: PackedVector2Array, color: Color, ink: Color, width: float) -> void:
	fill(c, points, color)
	outline(c, points, width, ink)


## Lavis de pinceau sec : bandes parallèles effilochées, aux bouts irréguliers.
static func dry_brush(c: CanvasItem, rect: Rect2, color: Color, seed_value: int, gaps: float = 0.12) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var rows: int = maxi(6, int(rect.size.y / 1.6))
	for i: int in range(rows):
		var t: float = (i + 0.5) / rows
		var edge: float = 1.0 - pow(absf(t * 2.0 - 1.0), 3.0)
		var ragged: float = rect.size.y * (0.12 + 0.5 * (1.0 - edge))
		var x0: float = rect.position.x + rng.randf() * ragged
		var x1: float = rect.end.x - rng.randf() * ragged * 1.4
		var y: float = rect.position.y + rect.size.y * t
		var h: float = rect.size.y / rows * rng.randf_range(0.9, 1.7)
		var sag: float = rng.randf_range(-0.8, 0.8)
		var broken: bool = rng.randf() < gaps or t < 0.08 or t > 0.92
		var cut: float = lerpf(x0, x1, rng.randf_range(0.55, 0.9))
		fill(c, PackedVector2Array([Vector2(x0, y), Vector2(cut if broken else x1, y + sag),
			Vector2((cut if broken else x1) - h, y + sag + h), Vector2(x0 + h, y + h)]), color)
		if broken:
			var again: float = lerpf(cut, x1, rng.randf_range(0.15, 0.5))
			fill(c, PackedVector2Array([Vector2(again, y), Vector2(x1, y + sag),
				Vector2(x1 - h, y + sag + h * 0.7), Vector2(again + h, y + h * 0.7)]), color)


const LEAF: Array = [0, -10, 1.6, -5.4, 5.2, -8.4, 4.6, -3.6, 10, -4, 6, -0.4, 8.6, 3.4, 3.4, 2.4, 2.4, 5.6,
	0.5, 3.4, 0.4, 9, -0.4, 9, -0.5, 3.4, -2.4, 5.6, -3.4, 2.4, -8.6, 3.4, -6, -0.4, -10, -4, -4.6, -3.6,
	-5.2, -8.4, -1.6, -5.4]


static func leaf(c: CanvasItem, at: Vector2, size: float, angle: float, color: Color) -> void:
	fill(c, moved(pts(LEAF), at, size / 10.0, angle), color)
	if size > 4.0:
		var dir: Vector2 = Vector2.UP.rotated(angle) * size
		c.draw_line(at - dir * 0.4, at + dir * 0.7, color.darkened(0.35), size * 0.07)


## Grappe de feuilles d'érable aux teintes stables.
static func foliage(c: CanvasItem, rng: RandomNumberGenerator, center: Vector2, spread: Vector2,
		count: int, size: float) -> void:
	var tones: Array[Color] = [Color("8e2a14"), Color("b93d1c"), Color("d2512a"), Color("e36c34"),
		Color("ee8d49")]
	for i: int in range(count):
		var r: float = sqrt(rng.randf())
		var t: float = rng.randf() * TAU
		var at: Vector2 = center + Vector2(cos(t) * spread.x, sin(t) * spread.y) * r
		var depth: float = float(i) / count
		var color: Color = tones[clampi(int(depth * 3.6 + rng.randf() * 1.8), 0, 4)]
		leaf(c, at, size * rng.randf_range(0.65, 1.15), rng.randf_range(-1.2, 1.2), color)


## Hachures à 45° découpées dans un losange.
static func hatch_lines(diamond: PackedVector2Array, spacing: float) -> PackedVector2Array:
	var center: Vector2 = (diamond[0] + diamond[2]) * 0.5
	var half: Vector2 = Vector2(diamond[1].x - center.x, diamond[2].y - center.y)
	var lines: PackedVector2Array = PackedVector2Array()
	var normal: Vector2 = Vector2(1, 1).normalized()
	var reach: float = half.length()
	var d: float = -reach
	while d <= reach:
		var base: Vector2 = normal * d
		var along: Vector2 = Vector2(1, -1).normalized()
		var segment: PackedVector2Array = PackedVector2Array([base - along * reach * 2.0, base + along * reach * 2.0])
		for part: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(segment, PackedVector2Array([
				Vector2(0, -half.y), Vector2(half.x, 0), Vector2(0, half.y), Vector2(-half.x, 0)])):
			lines.append(center + part[0])
			lines.append(center + part[part.size() - 1])
		d += spacing
	return lines
