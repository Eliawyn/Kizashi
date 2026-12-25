extends "res://scripts/view/painters/painter.gd"
## Fond non interactif : papier, soleil, crêtes au lavis, pagodes, pin, torii, érables et titre.
## Les détails restent sur les marges du plateau.

const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const Art := preload("res://scripts/view/art.gd")

var screen: Vector2 = Vector2(390, 844)
var board: Transform2D = Transform2D.IDENTITY
var top_inset: float = 0.0
## Bas du bandeau : le soleil se place entre lui et le plateau.
var sky: float = 120.0
var compact: bool = false


func _init() -> void:
	super()
	set_pigment(0.035, 0.04, 30.0)
	if _illustrated():
		material = null


func arrange(p_screen: Vector2, p_board: Transform2D, p_top_inset: float, p_sky: float, p_compact: bool) -> void:
	screen = p_screen
	board = p_board
	top_inset = p_top_inset
	sky = p_sky
	compact = p_compact
	box = Rect2(Vector2.ZERO, screen)


func _draw() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 311
	draw_rect(Rect2(Vector2.ZERO, screen), Color("f6eed9"))
	for i: int in range(26):
		var at: Vector2 = Vector2(rng.randf() * screen.x, rng.randf() * screen.y)
		Ink.fill(self, Ink.blob(rng, at, rng.randf_range(30, 110), rng.randf_range(16, 60), 0.35), Color("e6d6b018"))
	var back: Vector2 = board * Vector2(470, 86)
	var left: Vector2 = board * Vector2(29, 347)
	var right: Vector2 = board * Vector2(813, 289)
	var low: Vector2 = board * Vector2(372, 607)
	var unit: float = screen.x / 390.0
	var sun_at: Vector2 = Vector2(screen.x * 0.83, sky + (24.0 if compact else 46.0) * unit)
	var sun_r: float = (22.0 if compact else 35.0) * unit
	if not _stamp_sun(sun_at, sun_r):
		_sun(sun_at, sun_r)
	if not _stamp_mountains(unit, left, back, right):
		_ridge(rng, Vector2(screen.x * 0.44, back.y + 34 * unit), Vector2(screen.x * 1.04, right.y + 6 * unit), 78 * unit, Color("7d8c8a"))
		_ridge(rng, Vector2(-20, left.y - 44 * unit), Vector2(screen.x * 0.5, back.y + 18 * unit), 92 * unit, Color("6f807f"))
		_ridge(rng, Vector2(screen.x * 0.72, right.y - 40 * unit), Vector2(screen.x * 1.1, right.y + 16 * unit), 66 * unit, Color("4d6160"))
		_ridge(rng, Vector2(-30, left.y - 16 * unit), Vector2(screen.x * 0.33, left.y - 70 * unit), 74 * unit, Color("465958"))
	var crag: Vector2 = Vector2(screen.x * 0.15, lerpf(sky, left.y, 0.42))
	_pagoda(crag, 0.62 * unit, 4)
	_pagoda(Vector2(screen.x * 0.945, lerpf(back.y, right.y, 0.02) + 8 * unit), 0.4 * unit, 3)
	_mist(rng, Vector2(screen.x * 0.18, left.y - 34 * unit), 120 * unit)
	_mist(rng, Vector2(screen.x * 0.86, right.y - 26 * unit), 100 * unit)
	if not compact:
		if not _stamp_pine(Vector2(-8, top_inset + 62 * unit), unit):
			_pine(Vector2(-8, top_inset + 62 * unit), unit)
	_swirls(rng, low, unit)
	_torii(board * Vector2(398, 118), board.x.x * 1.25)
	if not _stamp_maples(unit, left, right, low):
		_maple(rng, Vector2(-6, left.y - 6 * unit), Vector2(34, -44) * unit, unit, 80)
		_maple(rng, Vector2(screen.x + 6, right.y - 2 * unit), Vector2(-30, -34) * unit, unit * 0.9, 60)
		_maple(rng, Vector2(screen.x + 8, low.y - 6 * unit), Vector2(-62, -24) * unit, unit, 84)
		_maple(rng, Vector2(-10, low.y - 20 * unit), Vector2(38, -16) * unit, unit * 0.8, 44)
	for i: int in range(12):
		var side: float = rng.randf_range(0.0, 0.2) if i % 2 == 0 else rng.randf_range(0.8, 1.0)
		Ink.leaf(self, Vector2(side * screen.x, rng.randf_range(back.y, low.y + 40)), rng.randf_range(3.0, 5.5) * unit,
			rng.randf() * TAU, [Color("c9502b"), Color("e07a43")][i % 2])
	if not _stamp_logo(unit):
		_title(unit)
	else:
		var origin: Vector2 = Vector2(14.0, top_inset + 11.0) if compact else Vector2(20.0 * unit, top_inset + 18.0)
		draw_set_transform(origin, -0.02, Vector2((0.72 if compact else 1.0) * unit, (0.72 if compact else 1.0) * unit))
		_seal(Vector2(214, 20))
		draw_set_transform(Vector2.ZERO)


func _illustrated() -> bool:
	return Art.exists("shared/sun.png") or Art.exists("shared/mountains.png") \
		or Art.exists("shared/maple.png") or Art.exists("shared/pine.png") \
		or Art.exists("home/logo.png")


func _stamp_sun(at: Vector2, r: float) -> bool:
	var tex: Texture2D = Art.texture("shared/sun.png")
	if tex == null:
		return false
	var side: float = r * 2.4
	draw_texture_rect(tex, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false)
	return true


func _stamp_mountains(unit: float, left: Vector2, back: Vector2, right: Vector2) -> bool:
	var tex: Texture2D = Art.texture("shared/mountains.png")
	if tex == null:
		return false
	var width: float = screen.x * 1.08
	var height: float = width
	var top: float = minf(left.y, minf(back.y, right.y)) - 210.0 * unit
	draw_texture_rect(tex, Rect2(Vector2(-screen.x * 0.04, top), Vector2(width, height)), false)
	return true


func _stamp_pine(at: Vector2, unit: float) -> bool:
	var tex: Texture2D = Art.texture("shared/pine.png")
	if tex == null:
		return false
	var height: float = 118.0 * unit
	var src: Vector2 = tex.get_size()
	var drawn: Vector2 = Vector2(height * src.x / src.y, height)
	var pivot: Vector2 = Vector2(0.49, 0.94)
	draw_texture_rect(tex, Rect2(at - pivot * drawn, drawn), false)
	return true


func _stamp_maples(unit: float, left: Vector2, right: Vector2, low: Vector2) -> bool:
	var tex: Texture2D = Art.texture("shared/maple.png")
	if tex == null:
		return false
	_stamp_maple(tex, Vector2(-6, left.y - 6 * unit), 132.0 * unit, false)
	_stamp_maple(tex, Vector2(screen.x + 6, right.y - 2 * unit), 118.0 * unit, true)
	_stamp_maple(tex, Vector2(screen.x + 8, low.y - 6 * unit), 140.0 * unit, true)
	_stamp_maple(tex, Vector2(-10, low.y - 20 * unit), 108.0 * unit, false)
	return true


func _stamp_maple(tex: Texture2D, attach: Vector2, width: float, flip: bool) -> void:
	var src: Vector2 = tex.get_size()
	var drawn: Vector2 = Vector2(width, width * src.y / src.x)
	var pivot: Vector2 = Vector2(0.10, 0.22)
	if flip:
		draw_set_transform(attach, 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect(tex, Rect2(-pivot * drawn, drawn), false)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(tex, Rect2(attach - pivot * drawn, drawn), false)


func _stamp_logo(unit: float) -> bool:
	var tex: Texture2D = Art.texture("home/logo.png")
	if tex == null:
		return false
	var height: float = (28.0 if compact else 40.0) * unit
	var src: Vector2 = tex.get_size()
	var drawn: Vector2 = Vector2(height * src.x / src.y, height)
	var origin: Vector2 = Vector2(14.0, top_inset + 8.0) if compact else Vector2(16.0 * unit, top_inset + 12.0)
	draw_texture_rect(tex, Rect2(origin, drawn), false)
	return true


func _sun(at: Vector2, r: float) -> void:
	Ink.fill(self, Ink.ellipse(at, r, r, 48), Color("cf4a30"))
	for i: int in range(26):
		var y: float = r * (0.05 + 0.95 * i / 26.0)
		var half: float = sqrt(maxf(0.0, r * r - y * y))
		var x: float = sin(i * 12.9) * half * 0.6
		var w: float = half * (0.15 + 0.5 * absf(sin(i * 4.7))) * i / 26.0
		Ink.stroke(self, PackedVector2Array([at + Vector2(x - w, y), at + Vector2(x + w, y - 0.6)]), 0.5, 1.5, Color("f5ead1b0"))
	for i: int in range(5):
		Ink.stroke(self, Ink.arc([at.x - r * 0.8, at.y - r * 0.5 + i * r * 0.2, at.x, at.y - r * 0.62 + i * r * 0.21, at.x + r * 0.8, at.y - r * 0.44 + i * r * 0.2]),
			0.5, 1.6, Color("e4705080"))


## Crête : encre dense en haut, diluée jusqu'au papier en bas.
func _ridge(rng: RandomNumberGenerator, from: Vector2, to: Vector2, height: float, color: Color) -> void:
	var count: int = 26
	var crest: PackedVector2Array = PackedVector2Array()
	for i: int in range(count + 1):
		var t: float = float(i) / count
		var hump: float = 0.45 + 0.4 * sin(t * 7.0 + from.x) * sin(t * 3.1 + 1.0) + rng.randf_range(-0.09, 0.09)
		crest.append(from.lerp(to, t) - Vector2(0, height * hump * (0.35 + 0.65 * sin(PI * clampf(t, 0.03, 0.97)))))
	for i: int in range(count):
		var a: Vector2 = crest[i]
		var b: Vector2 = crest[i + 1]
		var base_a: Vector2 = Vector2(a.x, maxf(from.lerp(to, float(i) / count).y, a.y + 8) + height * 0.35)
		var base_b: Vector2 = Vector2(b.x, maxf(from.lerp(to, float(i + 1) / count).y, b.y + 8) + height * 0.35)
		var top: Color = Color(color, 0.62)
		var none: Color = Color(color.lerp(Color("f5ead1"), 0.7), 0.0)
		draw_polygon(PackedVector2Array([a, b, base_b, base_a]), PackedColorArray([top, top, none, none]))
		if i % 2 == 0:
			var foot: Vector2 = a + Vector2(rng.randf_range(-9, 9), height * rng.randf_range(0.25, 0.6))
			Ink.stroke(self, PackedVector2Array([a, a.lerp(foot, 0.5) + Vector2(rng.randf_range(-3, 3), 0), foot]), 2.2, 0.3, Color(color.darkened(0.4), 0.34))
	Ink.stroke(self, crest, 1.3, 0.8, Color(color.darkened(0.5), 0.55))


func _mist(rng: RandomNumberGenerator, at: Vector2, size: float) -> void:
	for i: int in range(9):
		var p: Vector2 = at + Vector2(rng.randf_range(-size, size), rng.randf_range(-0.2, 0.25) * size)
		Ink.fill(self, Ink.ellipse(p, size * rng.randf_range(0.3, 0.6), size * rng.randf_range(0.05, 0.11)), Color("f7eed830"))


func _pagoda(at: Vector2, k: float, floors: int) -> void:
	draw_set_transform(at, 0.0, Vector2(k, k))
	var ink: Color = Color("33393a")
	Ink.shape(self, Ink.pts([-46, 34, -34, 6, -22, 0, 24, 0, 36, 10, 52, 36, 20, 52, -20, 50]), Color("66716c"), ink, 1.6)
	Ink.fill(self, Ink.pts([-30, 8, -20, 2, 4, 4, -8, 22, -26, 28]), Color("8f978d"))
	var y: float = 0.0
	for i: int in range(floors):
		var w: float = 19.0 - i * 3.2
		Ink.fill(self, Ink.pts([-w * 0.72, y, w * 0.72, y, w * 0.68, y - 12, -w * 0.68, y - 12]), Color("a8492f"))
		for x: float in [-0.45, 0.0, 0.45]:
			Ink.stroke(self, Ink.pts([x * w, y, x * w, y - 12]), 1.4, 1.4, Color("4c2a20"))
		Ink.shape(self, Ink.curve([-w - 9, y - 11, -w * 0.7, y - 16, 0, y - 22, w * 0.7, y - 16, w + 9, y - 11, 0, y - 12], 4), Color("4a5553"), ink, 1.2)
		y -= 19.0
	Ink.stroke(self, Ink.pts([0, y + 2, 0, y - 15]), 2.4, 0.8, ink)
	draw_set_transform(Vector2.ZERO)


func _pine(at: Vector2, k: float) -> void:
	draw_set_transform(at, 0.0, Vector2(k, k))
	var bark: Color = Color("2a2624")
	Ink.stroke(self, Ink.arc([-6, 34, 18, 22, 34, 4, 62, -8, 92, -6]), 9.0, 1.6, bark)
	Ink.stroke(self, Ink.arc([20, 20, 30, 30, 52, 32, 70, 26]), 4.4, 1.0, bark)
	Ink.stroke(self, Ink.arc([34, 4, 30, -20, 44, -36]), 4.2, 1.0, bark)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for pad: Array in [[10, 8, 24], [40, -36, 26], [62, -14, 24], [90, -10, 20], [66, 22, 22], [36, 26, 18], [6, -26, 22]]:
		for i: int in range(34):
			var x: float = rng.randf_range(-pad[2], pad[2])
			var base: Vector2 = Vector2(pad[0] + x, pad[1] + absf(x) * 0.16)
			var tip: Vector2 = base + Vector2(x * 0.22 + rng.randf_range(-3, 3), rng.randf_range(-11, -4) * (1.0 - absf(x) / pad[2] * 0.6))
			Ink.stroke(self, PackedVector2Array([base, tip]), 1.7, 0.4, [Color("20302b"), Color("33463a"), Color("4b5c48")][i % 3])
	draw_set_transform(Vector2.ZERO)


func _torii(at: Vector2, k: float) -> void:
	draw_set_transform(at, 0.0, Vector2(k, k))
	Ink.fill(self, Ink.ellipse(Vector2(0, 2), 40, 9), Color("2a231c40"))
	for x: float in [-23.0, 23.0]:
		var lean: float = -signf(x) * 3.0
		Ink.shape(self, Ink.pts([x - 4, 4, x - 3 + lean, -56, x + 3 + lean, -56, x + 4, 4]), Color("bb3f27"), LINE, 2.2)
		Ink.shape(self, Ink.pts([x - 5.4, 5, x - 5, -5, x + 5, -5, x + 5.4, 5]), Color("35302c"), LINE, 1.6)
	Ink.shape(self, Ink.pts([-30, -42, 30, -42, 30, -36, -30, -36]), Color("a83621"), LINE, 2.0)
	Ink.shape(self, Ink.pts([-3, -53, 3, -53, 3, -42, -3, -42]), Color("a83621"), LINE, 1.6)
	Ink.shape(self, Ink.smooth(Ink.pts([-41, -66, -22, -62, 0, -61, 22, -62, 41, -66, 38, -56, 20, -53, 0, -52, -20, -53, -38, -56]), true, 3), Color("c4472d"), LINE, 2.2)
	Ink.stroke(self, Ink.arc([-42, -67, -20, -63.5, 0, -62.5, 20, -63.5, 42, -67]), 4.2, 4.2, Color("2b2725"))
	Ink.stroke(self, Ink.arc([-20, -35, -10, -29, 0, -31, 10, -29, 20, -35]), 2.6, 2.6, Color("c9a86a"))
	for x: float in [-10.0, 0.0, 10.0]:
		Ink.fill(self, Ink.pts([x - 2, -29, x + 2, -29, x + 3, -21, x, -23, x - 3, -21]), Color("f4ead0"))
	draw_set_transform(Vector2.ZERO)


func _maple(rng: RandomNumberGenerator, root: Vector2, reach: Vector2, k: float, leaves: int) -> void:
	var bark: Color = Color("3a2a22")
	var tip: Vector2 = root + reach
	Ink.stroke(self, Ink.smooth(PackedVector2Array([root, root + reach * Vector2(0.35, 0.6), root + reach * Vector2(0.75, 0.75), tip]), false), 6.0 * k, 1.0, bark)
	Ink.stroke(self, PackedVector2Array([root + reach * Vector2(0.35, 0.6), root + reach * Vector2(0.4, 1.25)]), 3.0 * k, 0.8, bark)
	Ink.stroke(self, PackedVector2Array([root + reach * Vector2(0.6, 0.7), root + reach * Vector2(1.1, 0.35)]), 2.4 * k, 0.6, bark)
	for part: Array in [[0.25, 0.35, 0.3], [0.45, 1.15, 0.3], [0.95, 0.95, 0.24], [1.0, 0.3, 0.16]]:
		Ink.foliage(self, rng, root + reach * Vector2(part[0], part[1]), Vector2(27, 19) * k, int(leaves * float(part[2])), 7.4 * k)


func _swirls(rng: RandomNumberGenerator, low: Vector2, k: float) -> void:
	for p: Vector2 in [Vector2(0.1, 14), Vector2(0.72, 22), Vector2(0.95, 74), Vector2(0.02, 92)]:
		var at: Vector2 = Vector2(p.x * screen.x, low.y + p.y * k)
		for i: int in range(3):
			var line: PackedVector2Array = PackedVector2Array()
			for j: int in range(15):
				var t: float = j / 14.0
				line.append(at + Vector2(i * 22 - 20, i * 6 - 4) * k + Vector2(cos(t * 6.4 + i), sin(t * 6.4 + i) * 0.55) * (3.0 + 13.0 * t) * k)
			Ink.stroke(self, line, 1.0, 4.4 * k, Color("cdb58a60"))
		Ink.stroke(self, PackedVector2Array([at + Vector2(-46, 12) * k, at + Vector2(rng.randf_range(30, 60), 13) * k]), 0.8, 3.4, Color("cdb58a60"))


## Titre au pinceau, tracé trait par trait : aucune police requise.
func _title(k: float) -> void:
	var s: float = (0.72 if compact else 1.0) * k
	var origin: Vector2 = Vector2(14.0, top_inset + 11.0) if compact else Vector2(20.0 * k, top_inset + 18.0)
	draw_set_transform(origin, -0.02, Vector2(s, s))
	var ink: Color = Color("1a1f20")
	var strokes: Array = [
		[[4, 2, 6, 22, 1, 45], 8.5, 5.0], [[33, 1, 20, 14, 6, 24], 3.4, 7.0], [[8, 21, 22, 33, 41, 43], 5.0, 9.0],
		[[50, 11, 50, 26, 47, 42], 7.0, 5.0],
		[[60, 13, 74, 12, 86, 10], 4.0, 7.0], [[85, 11, 74, 26, 61, 40], 6.0, 4.0], [[60, 41, 74, 39, 91, 40], 5.0, 8.0],
		[[111, 8, 104, 24, 95, 43], 3.6, 6.4], [[111, 8, 118, 25, 124, 42], 5.0, 8.4], [[100, 30, 110, 28, 120, 28], 3.0, 4.6],
		[[150, 12, 139, 9, 131, 17, 141, 25, 151, 32, 144, 42, 130, 40], 3.6, 5.6],
		[[161, 8, 162, 25, 159, 43], 7.0, 5.0], [[184, 6, 183, 24, 184, 44], 7.0, 5.4], [[161, 26, 172, 24, 184, 24], 4.0, 4.6],
		[[199, 3, 198, 22, 194, 45], 8.0, 4.4],
	]
	for item: Array in strokes:
		var line: PackedVector2Array = Ink.smooth(Ink.pts(item[0]), false, 7)
		Ink.stroke(self, line, item[1], item[2], ink, 1.4)
		var dir: Vector2 = (line[line.size() - 1] - line[line.size() - 3]).normalized()
		for i: int in range(3):
			var side: Vector2 = dir.orthogonal() * (i - 1) * float(item[2]) * 0.34
			Ink.stroke(self, PackedVector2Array([line[line.size() - 1] + side, line[line.size() - 1] + side + dir * (4.0 + i * 1.7)]), 1.8, 0.3, ink)
	_seal(Vector2(214, 20))
	draw_set_transform(Vector2.ZERO)


## Sceau « présage », en traits simplifiés.
func _seal(at: Vector2) -> void:
	var stamp: PackedVector2Array = Ink.smooth(PackedVector2Array([at, at + Vector2(13, -0.6), at + Vector2(25, 0.4), at + Vector2(25.6, 13), at + Vector2(25, 26),
		at + Vector2(12, 26.6), at + Vector2(0, 26), at + Vector2(-0.6, 13)]), true, 4)
	Ink.fill(self, stamp, Color("b83a24"))
	var c: Color = Color("f7ecd3")
	for part: Array in [[10.5, 4, 10, 14, 5, 22], [15, 4, 15, 19, 21, 21, 21.5, 17], [4.5, 8, 8, 11], [4, 17, 8.5, 14], [21, 7, 17, 11], [21.5, 14.5, 17.5, 13.5]]:
		Ink.stroke(self, Ink.moved(Ink.smooth(Ink.pts(part), false, 5), at), 2.0, 1.6, c)
