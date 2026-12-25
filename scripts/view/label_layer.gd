extends Node2D
## Étiquettes à taille constante, ancrées à leur propriétaire. Purement passives.

const LabelLayout := preload("res://scripts/view/label_layout.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Fonts := preload("res://scripts/ui/ui_theme.gd")
const Icons := preload("res://scripts/view/icons.gd")

const TEXT_SIZE: int = 14
const HEIGHT: float = 22.0

## Demandes brutes : {anchor, text, icon, color, below, priority, owner}
var requests: Array[Dictionary] = []
var bounds: Rect2 = Rect2(0, 0, 390, 844)
## Dernier placement, exposé pour les tests de lisibilité.
var placed: Array[Dictionary] = []


func show_labels(p_requests: Array[Dictionary], p_bounds: Rect2, faces: Dictionary = {}) -> void:
	requests = p_requests
	requests.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["priority"] > b["priority"])
	bounds = p_bounds
	var wanted: Array[Dictionary] = []
	for r: Dictionary in requests:
		var width: float = 10.0
		if r["icon"] != &"":
			width += 17.0
		if r["text"] != "":
			width += Fonts.display_font().get_string_size(r["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x + 2.0
		var anchor: Vector2 = r["anchor"]
		var size: Vector2 = Vector2(maxf(width, HEIGHT), HEIGHT)
		var top: float = anchor.y if r["below"] else anchor.y - HEIGHT - 5.0
		wanted.append({"rect": Rect2(Vector2(anchor.x - size.x * 0.5, top), size), "small": Vector2(HEIGHT, HEIGHT), "owner": r["owner"]})
	placed = LabelLayout.place(wanted, bounds, faces)
	queue_redraw()


func _draw() -> void:
	for i: int in range(requests.size()):
		_chip(requests[i], placed[i])


func _chip(r: Dictionary, spot: Dictionary) -> void:
	var rect: Rect2 = spot["rect"]
	var color: Color = r["color"]
	var anchor: Vector2 = r["anchor"]
	if spot["moved"]:
		var from: Vector2 = Vector2(clampf(anchor.x, rect.position.x + 5, rect.end.x - 5), rect.end.y if anchor.y > rect.end.y else rect.position.y)
		draw_line(from, anchor, Palette.PAPER, 4.0, true)
		draw_line(from, anchor, color, 1.8, true)
	elif not r["below"]:
		var x: float = clampf(anchor.x, rect.position.x + 7, rect.end.x - 7)
		var tip: PackedVector2Array = PackedVector2Array([Vector2(x - 5, rect.end.y - 1), Vector2(x + 5, rect.end.y - 1), Vector2(x, rect.end.y + 5)])
		draw_colored_polygon(tip, color)
		draw_polyline(PackedVector2Array([tip[0], tip[2], tip[1]]), Palette.PAPER, 1.3, true)
	draw_style_box(Fonts.chip(color), rect)
	var x_text: float = rect.position.x + 5.0
	if r["icon"] != &"":
		var middle: Vector2 = rect.get_center() if spot["reduced"] or r["text"] == "" else Vector2(rect.position.x + 12.0, rect.get_center().y)
		Icons.draw(self, r["icon"], middle, 7.0, Palette.PAPER)
		x_text += 17.0
	if r["text"] != "" and (not spot["reduced"] or r["icon"] == &""):
		draw_string(Fonts.display_font(), Vector2(x_text, rect.end.y - 6.0), r["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, Palette.PAPER)
