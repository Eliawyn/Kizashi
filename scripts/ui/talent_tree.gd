extends Control
## Arbre vertical : hexagones, liaisons, niveaux, boutons + et −.

signal picked(id: String)
signal plus_pressed(id: String)
signal minus_pressed(id: String)

const Talents := preload("res://scripts/core/talents.gd")
const MetaState := preload("res://scripts/core/meta_state.gd")
const Art := preload("res://scripts/view/art.gd")
const Fonts := preload("res://scripts/ui/ui_theme.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Ink := preload("res://scripts/view/ink.gd")

const ROWS: Dictionary = {
	"heros": [["V1", "H1", "H2"], ["V2", "P3"], ["V4", "P5"], ["V5"]],
	"sorts": [["P2", "I2", "T1"], ["S1", "I1", "T3"], ["S5", "T2"],
		["I3", "I5", "T4"], ["I4"], ["I6"], ["S2", "S6"]],
	"mobilite": [["M1"], ["M2", "M4"], ["M3"], ["M5"]],
	"support": [["V3", "A0"], ["P4", "A1", "S4"], ["A2"], ["A3"]],
	"corps": [["W0"], ["P1", "W1", "W2"], ["S3", "W3"], ["W4"]],
}
const ROW_H: float = 132.0
const HEX_R: float = 26.0

var meta: MetaState
var tab: String = "heros"
var focus: String = ""

var _spots: Dictionary = {}
var _hits: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func show_branch(p_meta: MetaState, p_tab: String, p_focus: String) -> void:
	meta = p_meta
	tab = p_tab
	focus = p_focus
	var rows: Array = ROWS.get(tab, [])
	custom_minimum_size = Vector2(0, float(rows.size()) * ROW_H + 16.0)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	_spots.clear()
	_hits.clear()
	if meta == null or size.x < 8.0:
		return
	var rows: Array = ROWS.get(tab, [])
	for r: int in range(rows.size()):
		var ids: Array = rows[r]
		for i: int in range(ids.size()):
			var id: String = str(ids[i])
			var x: float = size.x * (float(i) + 0.5) / float(ids.size())
			var y: float = 36.0 + float(r) * ROW_H
			_spots[id] = Vector2(x, y)
	for id: String in _spots:
		_draw_links(id, rows)
	for id: String in _spots:
		_draw_node(id)


func _row_of(id: String, rows: Array) -> int:
	for r: int in range(rows.size()):
		if id in rows[r]:
			return r
	return -1


func _draw_links(id: String, rows: Array) -> void:
	var data: Dictionary = Talents.node(id)
	var dest: Vector2 = _spots[id]
	var dest_row: int = _row_of(id, rows)
	var reqs: Array[String] = []
	for req: String in data.get("all", []):
		reqs.append(req)
	if data.has("need_level"):
		for key: String in data["need_level"]:
			if not str(key) in reqs:
				reqs.append(str(key))
	for req: String in reqs:
		if not _spots.has(req):
			continue
		if dest_row - _row_of(req, rows) > 2:
			continue
		var src: Vector2 = _spots[req]
		var lit: bool = Talents.acquired(meta, req) > 0
		var color: Color = Palette.GOLD if lit else Color(Palette.INK, 0.35)
		draw_line(src + Vector2(0, HEX_R), dest - Vector2(0, HEX_R + 2.0), Color(Palette.PAPER, 0.9), 6.0, true)
		draw_line(src + Vector2(0, HEX_R), dest - Vector2(0, HEX_R + 2.0), color, 3.0 if lit else 2.0, true)


func _draw_node(id: String) -> void:
	var data: Dictionary = Talents.node(id)
	var center: Vector2 = _spots[id]
	var level: int = Talents.acquired(meta, id)
	var ceiling: int = int(data.get("max", 1))
	var locked: bool = level == 0 and not Talents.prereqs_met(meta, id)
	var hex: PackedVector2Array = _hex(center, HEX_R)
	var fill: Color = Palette.PAPER_DARK
	if level > 0:
		fill = Color("efe0b0")
	elif locked:
		fill = Color("d5d0c4")
	elif Talents.can_buy(meta, id):
		fill = Color("e7f0ea")
	Ink.fill(self, hex, fill)
	var border: Color = Palette.GOLD if id == focus or level > 0 else Palette.INK
	var closed: PackedVector2Array = hex.duplicate()
	closed.append(hex[0])
	draw_polyline(closed, border, 3.2 if id == focus else 2.0, true)
	var stamp: String = str(data.get("icon", ""))
	var tex: Texture2D = Art.texture(stamp) if stamp != "" else null
	if tex != null:
		var box: Rect2 = Rect2(center - Vector2(16, 16), Vector2(32, 32))
		draw_texture_rect(tex, Art.fitted(tex, box), false, Color(1, 1, 1, 0.45 if locked else 1.0))
	if locked and Art.exists("kizashi_e/ui_verrou.png"):
		var lock: Texture2D = Art.texture("kizashi_e/ui_verrou.png")
		draw_texture_rect(lock, Rect2(center + Vector2(8, -HEX_R - 2.0), Vector2(16, 16)), false)
	var name: String = str(data.get("name", id))
	var font: Font = Fonts.text_font()
	var room: float = maxf(48.0, size.x / 3.0 - 8.0)
	var name_size: int = 11
	while name_size > 8 and font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x > room:
		name_size -= 1
	var name_w: float = font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	draw_string(font, Vector2(center.x - name_w * 0.5, center.y + HEX_R + 14.0), name,
		HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, Palette.INK)
	var tally: String = "%d/%d" % [level, ceiling]
	var tally_w: float = font.get_string_size(tally, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(font, Vector2(center.x - tally_w * 0.5, center.y + HEX_R + 26.0), tally,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Palette.INK_SOFT)
	var minus: Rect2 = Rect2()
	var plus: Rect2 = Rect2()
	if id != "W0":
		minus = Rect2(center.x - 42.0, center.y + HEX_R + 30.0, 38.0, 34.0)
		plus = Rect2(center.x + 4.0, center.y + HEX_R + 30.0, 38.0, 34.0)
		_draw_step(minus, "−", Talents.can_refund(meta, id))
		_draw_step(plus, "+", Talents.can_buy(meta, id))
	_hits.append({
		"id": id,
		"node": Rect2(center - Vector2(HEX_R + 4.0, HEX_R + 4.0), Vector2(HEX_R * 2.0 + 8.0, HEX_R * 2.0 + 28.0)),
		"minus": minus,
		"plus": plus,
	})


func _draw_step(rect: Rect2, caption: String, enabled: bool) -> void:
	var back: Color = Palette.WATER if enabled else Color(Palette.PAPER_DARK, 0.9)
	var ink: Color = Palette.PAPER if enabled else Palette.NEUTRAL
	draw_style_box(Fonts.box(back, Palette.INK if enabled else Palette.NEUTRAL, 1, 6), rect)
	var font: Font = Fonts.display_font()
	var w: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(font, Vector2(rect.position.x + (rect.size.x - w) * 0.5, rect.position.y + 22.0),
		caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)


func _hex(center: Vector2, radius: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(6):
		var angle: float = deg_to_rad(-90.0 + float(i) * 60.0)
		pts.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return pts


func _gui_input(event: InputEvent) -> void:
	var at: Vector2 = Vector2.ZERO
	var pressed: bool = false
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event
		pressed = mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
		at = mouse.position
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		pressed = touch.pressed
		at = touch.position
	if not pressed:
		return
	for hit: Dictionary in _hits:
		if (hit["plus"] as Rect2).size.x > 0.0 and (hit["plus"] as Rect2).has_point(at):
			plus_pressed.emit(str(hit["id"]))
			accept_event()
			return
		if (hit["minus"] as Rect2).size.x > 0.0 and (hit["minus"] as Rect2).has_point(at):
			minus_pressed.emit(str(hit["id"]))
			accept_event()
			return
		if (hit["node"] as Rect2).has_point(at):
			picked.emit(str(hit["id"]))
			accept_event()
			return
