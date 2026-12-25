extends RefCounted
## Projection isométrique : seul endroit où une case devient un point et inversement.
## Repère local de référence : 844 × 650, origine au centre de A1.

const COLS: int = 7
const ROWS: int = 9
const FRAME: Vector2 = Vector2(844.0, 650.0)
const ORIGIN: Vector2 = Vector2(470.0, 115.0)
const HALF_W: float = 49.0
const HALF_H: float = 29.0
const EDGE_DEPTH: float = 27.0
const INVALID: Vector2i = Vector2i(-1, -1)
## Les Vector2 sont en simple précision ; 1e-4 couvre l'aller-retour après mise à l'échelle.
const TOLERANCE: float = 1.0e-4


static func in_grid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < COLS and cell.y >= 0 and cell.y < ROWS


static func reading_index(cell: Vector2i) -> int:
	return cell.y * COLS + cell.x


static func center(cell: Vector2i) -> Vector2:
	return center_f(Vector2(cell))


static func center_f(cell: Vector2) -> Vector2:
	return ORIGIN + Vector2((cell.x - cell.y) * HALF_W, (cell.x + cell.y) * HALF_H)


static func diamond(cell: Vector2i, factor: float = 1.0) -> PackedVector2Array:
	var c: Vector2 = center(cell)
	return PackedVector2Array([
		c + Vector2(0.0, -HALF_H) * factor,
		c + Vector2(HALF_W, 0.0) * factor,
		c + Vector2(0.0, HALF_H) * factor,
		c + Vector2(-HALF_W, 0.0) * factor,
	])


static func in_diamond(local: Vector2, cell: Vector2i) -> bool:
	var d: Vector2 = (local - center(cell)).abs()
	return d.x / HALF_W + d.y / HALF_H <= 1.0 + TOLERANCE


## Case sous un point local, ou INVALID. Sur une arête, le plus petit indice de lecture gagne.
static func local_to_cell(local: Vector2) -> Vector2i:
	var u: float = (local.x - ORIGIN.x) / HALF_W
	var v: float = (local.y - ORIGIN.y) / HALF_H
	var candidate: Vector2i = Vector2i(floori((u + v) / 2.0 + 0.5), floori((v - u) / 2.0 + 0.5))
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var cell: Vector2i = candidate + Vector2i(dx, dy)
			if in_grid(cell) and in_diamond(local, cell):
				return cell
	return INVALID


## Cadre 844 × 650 centré dans `area`, échelle uniforme.
static func fit(area: Rect2) -> Transform2D:
	var s: float = maxf(0.01, minf(area.size.x / FRAME.x, area.size.y / FRAME.y))
	var origin: Vector2 = area.position + (area.size - FRAME * s) * 0.5
	return Transform2D(0.0, Vector2(s, s), 0.0, origin)


static func screen_to_cell(board: Transform2D, point: Vector2) -> Vector2i:
	return local_to_cell(board.affine_inverse() * point)


## Ordre de dessin : Y des pieds, puis X, puis identifiant.
static func drawn_before(foot_a: Vector2, id_a: int, foot_b: Vector2, id_b: int) -> bool:
	if not is_equal_approx(foot_a.y, foot_b.y):
		return foot_a.y < foot_b.y
	if not is_equal_approx(foot_a.x, foot_b.x):
		return foot_a.x < foot_b.x
	return id_a < id_b


static func cell_name(cell: Vector2i) -> String:
	if not in_grid(cell):
		return "hors grille"
	return char(65 + cell.x) + str(cell.y + 1)


static func parse_cell(text: String) -> Vector2i:
	if text.length() != 2:
		return INVALID
	var cell: Vector2i = Vector2i(text.unicode_at(0) - 65, text.unicode_at(1) - 49)
	return cell if in_grid(cell) else INVALID


static func manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
