extends Node2D
## Tout ce qui est peint sur le sol : portée, dangers hachurés, trajets, cible. Reçoit des
## données déjà filtrées par la connaissance et ne calcule aucune règle.

const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const Ink := preload("res://scripts/view/ink.gd")
const Palette := preload("res://scripts/view/palette.gd")

var reach: Array[Vector2i] = []
var zone: Array[Vector2i] = []
var blocked: Array[Vector2i] = []
var too_close: Array[Vector2i] = []
var impacts: Array[Vector2i] = []
var waiting: Array[Vector2i] = []
## Vector2i -> nombre de menaces
var danger: Dictionary = {}
var path: Array[Vector2i] = []
var path_from: Vector2i = IsoGrid.INVALID
var target: Vector2i = IsoGrid.INVALID
var target_ok: bool = true
var accent: Color = Palette.WATER
var inspected: Vector2i = IsoGrid.INVALID
var hints: Array[Vector2i] = []
## Vues d'intentions filtrées, par identifiant.
var intents: Dictionary = {}
var only_unit: int = -1
## Calque des flèches de pas, au-dessus des silhouettes : une flèche courte serait sinon cachée
## par l'unité et son arrivée translucide.
var over: Node2D


func _init() -> void:
	over = Node2D.new()
	over.draw.connect(_draw_steps)


func refresh() -> void:
	queue_redraw()
	over.queue_redraw()


func clear() -> void:
	reach = []
	zone = []
	blocked = []
	too_close = []
	impacts = []
	waiting = []
	danger = {}
	path = []
	target = IsoGrid.INVALID
	inspected = IsoGrid.INVALID
	hints = []
	intents = {}
	only_unit = -1
	refresh()


func _draw() -> void:
	for cell: Vector2i in danger:
		_danger_cell(cell)
	for cell: Vector2i in waiting:
		_wait_cell(cell)
	for cell: Vector2i in blocked:
		_blocked_cell(cell)
	for cell: Vector2i in too_close:
		_close_cell(cell)
	for cell: Vector2i in reach:
		_reach_cell(cell)
	for cell: Vector2i in zone:
		_zone_cell(cell)
	for cell: Vector2i in impacts:
		_impact_cell(cell)
	for id: int in intents:
		if only_unit < 0 or only_unit == id:
			_intent(intents[id])
	if inspected != IsoGrid.INVALID:
		_contour(inspected, 0.9, Palette.INK, 3.0)
	for cell: Vector2i in hints:
		_hint(cell)
	if not path.is_empty():
		_walk_path()
	if target != IsoGrid.INVALID:
		_target_mark()


func _draw_steps() -> void:
	for id: int in intents:
		var view: Dictionary = intents[id]
		if view["icon"] == &"pas" and view["to"] != IsoGrid.INVALID and (only_unit < 0 or only_unit == id):
			_arrow(over, IsoGrid.center(view["from"]), IsoGrid.center(view["to"]), Palette.tone(view["tone"]), 6.0, 1.0)


func _contour(cell: Vector2i, factor: float, color: Color, width: float) -> void:
	var d: PackedVector2Array = IsoGrid.diamond(cell, factor)
	d.append(d[0])
	d.append(d[1])
	draw_polyline(d, color, width, true)


func _danger_cell(cell: Vector2i) -> void:
	var d: PackedVector2Array = IsoGrid.diamond(cell, 0.97)
	draw_colored_polygon(d, Color(0.92, 0.36, 0.2, 0.36))
	draw_multiline(Ink.hatch_lines(d, 9.0), Color(Palette.RED, 0.62), 2.2, true)
	_contour(cell, 0.96, Color(Palette.RED, 0.75), 2.0)


func _zone_cell(cell: Vector2i) -> void:
	draw_colored_polygon(IsoGrid.diamond(cell, 0.86), Color(Palette.GOLD, 0.38))
	_contour(cell, 0.84, Color(Palette.GOLD, 0.95), 2.6)


func _reach_cell(cell: Vector2i) -> void:
	var under_danger: bool = danger.has(cell)
	draw_colored_polygon(IsoGrid.diamond(cell, 0.94), Color(0.27, 0.68, 0.62, 0.16 if under_danger else 0.34))
	_contour(cell, 0.9, Color(Palette.WATER, 0.9), 2.4)


func _blocked_cell(cell: Vector2i) -> void:
	var d: PackedVector2Array = IsoGrid.diamond(cell, 0.9)
	draw_multiline(Ink.hatch_lines(d, 8.0), Color(Palette.NEUTRAL, 0.7), 1.8, true)
	_contour(cell, 0.88, Color(Palette.NEUTRAL, 0.8), 1.8)


func _close_cell(cell: Vector2i) -> void:
	_contour(cell, 0.7, Color(Palette.NEUTRAL, 0.9), 2.2)
	var c: Vector2 = IsoGrid.center(cell)
	draw_line(c + Vector2(-10, 0), c + Vector2(10, 0), Palette.NEUTRAL, 3.0, true)


func _impact_cell(cell: Vector2i) -> void:
	var c: Vector2 = IsoGrid.center(cell)
	draw_circle(c, 11.0, Color(0.92, 0.5, 0.16, 0.85), false, 3.0, true)
	draw_line(c + Vector2(-7, -7), c + Vector2(7, 7), Color(0.92, 0.5, 0.16), 2.4, true)


func _wait_cell(cell: Vector2i) -> void:
	_contour(cell, 0.92, Color(Palette.GOLD, 0.9), 2.6)


func _aimed_cell(cell: Vector2i) -> void:
	var d: PackedVector2Array = IsoGrid.diamond(cell, 0.88)
	d.append(d[0])
	draw_polyline(d, Color(Palette.RED, 0.85), 2.4, true)
	_contour(cell, 0.55, Color(Palette.RED, 0.7), 2.0)


func _hint(cell: Vector2i) -> void:
	var d: PackedVector2Array = IsoGrid.diamond(cell, 0.8)
	for i: int in range(4):
		var a: Vector2 = d[i]
		for next: Vector2 in [d[(i + 1) % 4], d[(i + 3) % 4]]:
			draw_line(a, a.lerp(next, 0.28), Palette.INK, 6.0, true)
			draw_line(a, a.lerp(next, 0.28), Palette.GOLD, 3.2, true)


## Double contour, posé après les hachures sans les effacer.
func _target_mark() -> void:
	var color: Color = accent if target_ok else Palette.NEUTRAL
	_contour(target, 0.97, Palette.PAPER, 8.0)
	_contour(target, 0.97, color, 4.6)
	_contour(target, 0.7, Palette.PAPER, 6.0)
	_contour(target, 0.7, color, 3.0)
	if not target_ok:
		var d: PackedVector2Array = IsoGrid.diamond(target, 0.42)
		for pair: Array in [[d[0].lerp(d[3], 0.5), d[2].lerp(d[1], 0.5)], [d[0].lerp(d[1], 0.5), d[2].lerp(d[3], 0.5)]]:
			draw_line(pair[0], pair[1], Palette.PAPER, 9.0, true)
			draw_line(pair[0], pair[1], color, 5.0, true)


func _walk_path() -> void:
	var line: PackedVector2Array = PackedVector2Array([IsoGrid.center(path_from)])
	for cell: Vector2i in path:
		line.append(IsoGrid.center(cell))
	draw_polyline(line, Palette.PAPER, 9.0, true)
	draw_polyline(line, Palette.WATER, 5.0, true)
	for i: int in range(1, line.size()):
		draw_circle(line[i], 8.0, Palette.PAPER, true, -1.0, true)
		draw_circle(line[i], 5.6, Palette.WATER, true, -1.0, true)


func _intent(view: Dictionary) -> void:
	var from: Vector2i = view["from"]
	if from == IsoGrid.INVALID:
		return
	var to: Vector2i = view["to"]
	var aim: Vector2i = view["target"]
	var color: Color = Palette.tone(view["tone"])
	match view["icon"]:
		&"tir":
			_arrow(self, IsoGrid.center(from), IsoGrid.center(aim), color, 4.0, 0.86)
			_strike_mark(aim)
		&"charge":
			if to != from:
				_arrow(self, IsoGrid.center(from), IsoGrid.center(to), color, 8.0, 1.0)
			_strike_mark(aim)
		&"frappe":
			_strike_mark(aim)
		&"pousse":
			_strike_mark(aim)
			if view.get("push", IsoGrid.INVALID) != IsoGrid.INVALID:
				_arrow(self, IsoGrid.center(aim), IsoGrid.center(view["push"]), color, 5.0, 0.9)
		&"marque":
			for cell: Vector2i in view.get("aimed", []):
				_aimed_cell(cell)
		&"abat", &"croix", &"anneau", &"eventail":
			for cell: Vector2i in view.get("danger", []):
				_aimed_cell(cell)
			_strike_mark(aim)
		&"bouclier":
			var a: Vector2 = IsoGrid.center(from)
			var b: Vector2 = IsoGrid.center(aim)
			draw_dashed_line(a, b, Palette.PAPER, 7.0, 12.0, true, true)
			draw_dashed_line(a, b, Palette.HEAL, 4.0, 12.0, true, true)
		&"soin":
			var a: Vector2 = IsoGrid.center(from)
			var b: Vector2 = IsoGrid.center(aim)
			draw_dashed_line(a, b, Palette.PAPER, 7.0, 12.0, true, true)
			draw_dashed_line(a, b, color, 4.0, 12.0, true, true)


func _arrow(c: CanvasItem, a: Vector2, b: Vector2, color: Color, width: float, reach_factor: float) -> void:
	var dir: Vector2 = (b - a).normalized()
	var start: Vector2 = a + dir * 16.0
	var tip: Vector2 = a + (b - a) * reach_factor
	var side: Vector2 = Vector2(-dir.y, dir.x)
	var size: float = 9.0 + width * 1.5
	var neck: Vector2 = tip - dir * size
	for pass_index: int in range(2):
		var grow: float = 4.0 if pass_index == 0 else 0.0
		var tint: Color = Palette.PAPER if pass_index == 0 else color
		c.draw_line(start, neck, tint, width + grow, true)
		var head: PackedVector2Array = PackedVector2Array([tip, neck + side * size * 0.62, neck - side * size * 0.62])
		c.draw_colored_polygon(head, tint)
		head.append(tip)
		c.draw_polyline(head, tint, 1.5 + grow, true)


func _strike_mark(cell: Vector2i) -> void:
	var c: Vector2 = IsoGrid.center(cell)
	for i: int in range(8):
		var dir: Vector2 = Vector2.from_angle(TAU * (i + 0.5) / 8.0) * Vector2(1.0, 0.6)
		draw_line(c + dir * 25.0, c + dir * 38.0, Palette.RED, 3.4, true)
