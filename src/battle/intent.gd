class_name Intent
extends Node2D
## The omen's thread: a glowing dotted vermilion line from the enemy to
## the tiles its attack will hit, the dots flowing toward the target.
## - line attacks (archer, charger) run straight along the ground, with
##   an arrowhead at the far end;
## - other attacks lob through the air from the enemy's hands to the
##   middle of the zone;
## - a bomb landing later gets a fainter arc with a "2".
## Drawn over the tiles and units (the battle keeps it the board's last
## child); follows the enemy as it moves.

var board: Board
## The enemy's pawn: where the threads start.
var source: Pawn
var cells: Array = []
var later: Array = []
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if board == null or source == null or not source.visible or source.modulate.a < 0.5:
		return
	var lifted := source.position + Vector2(0, -source.radius * 1.3 * source.scale.y)
	var grounded := source.position
	if not later.is_empty():
		_thread(lifted, grounded, later, 0.5, true)
	if not cells.is_empty():
		_thread(lifted, grounded, cells, 1.0, false)


func _thread(lifted: Vector2, grounded: Vector2, targets: Array, alpha: float, is_later: bool) -> void:
	var t := board.tile_size
	var color := Color(Ink.VERMILION, alpha)
	var straight := _is_line(targets)
	var from := grounded if straight else lifted
	var to: Vector2
	var points := PackedVector2Array()
	if straight:
		to = _farthest(targets)
		points = PackedVector2Array([from, to])
	else:
		to = _centroid(targets)
		# A lob: up into the air, plus a sideways bow toward the board's
		# middle so throws toward the camera still read as an arc.
		var mid := (from + to) / 2.0
		var lift := clampf(from.distance_to(to) * 0.45, t * 0.9, t * 2.4)
		var side := signf(board.size.x / 2.0 - mid.x)
		if side == 0.0:
			side = 1.0
		var normal := (to - from).normalized().orthogonal()
		normal = normal if signf(normal.x) == side or normal.x == 0.0 else -normal
		var control := mid + Vector2(0, -lift) + normal * lift * 0.45
		for i in 33:
			var k := i / 32.0
			points.append(from.lerp(control, k).lerp(control.lerp(to, k), k))
	# Dots spaced evenly along the curve, sliding toward the target.
	var spacing := t * 0.16
	var length := 0.0
	for i in points.size() - 1:
		length += points[i].distance_to(points[i + 1])
	var start := fmod(_time * t * (0.5 if is_later else 0.9), spacing)
	var d := start
	var end_gap := t * 0.3
	while d < length - end_gap:
		var p := _at(points, d)
		var fade := clampf(d / (t * 0.4), 0.2, 1.0)
		var k := board.depth_scale(p.y) if straight else 1.0
		draw_circle(p, t * 0.09 * k, Color(color, color.a * fade * 0.15))
		draw_circle(p, t * 0.036 * k, Color(Ink.EMBER, color.a * fade))
		d += spacing
	# Arrowhead (lines) or a small ring (arcs) where it lands.
	var tip := _at(points, length - end_gap * 0.6)
	var dir := (_at(points, length - end_gap * 0.4) - _at(points, length - end_gap)).normalized()
	if straight:
		var side := dir.orthogonal() * t * 0.11
		draw_colored_polygon(PackedVector2Array([tip + dir * t * 0.18, tip + side, tip - side]), Ink.EMBER)
		Ink.glow(self, tip, t * 0.3, color)
	else:
		Ink.glow(self, to, t * 0.45, color)
		draw_arc(to, t * 0.12, 0.0, TAU, 24, Ink.EMBER, maxf(2.0, t * 0.025), true)


func _at(points: PackedVector2Array, distance: float) -> Vector2:
	for i in points.size() - 1:
		var seg := points[i].distance_to(points[i + 1])
		if distance <= seg or i == points.size() - 2:
			return points[i].lerp(points[i + 1], clampf(distance / maxf(seg, 0.001), 0.0, 1.0))
		distance -= seg
	return points[points.size() - 1]


## True when every target is on the enemy's own row or column (the
## archer's arrow, the charger's run).
func _is_line(targets: Array) -> bool:
	var at: Vector2i = board.cell_at(source.position)
	if at == Board.NO_CELL or targets.size() < 2:
		return false
	var same_x := true
	var same_y := true
	for cell: Vector2i in targets:
		same_x = same_x and cell.x == at.x
		same_y = same_y and cell.y == at.y
	return same_x or same_y


func _farthest(targets: Array) -> Vector2:
	var best := board.cell_center(targets[0])
	for cell: Vector2i in targets:
		var p := board.cell_center(cell)
		if p.distance_to(source.position) > best.distance_to(source.position):
			best = p
	return best


func _centroid(targets: Array) -> Vector2:
	var sum := Vector2.ZERO
	for cell: Vector2i in targets:
		sum += board.cell_center(cell)
	return sum / targets.size()
