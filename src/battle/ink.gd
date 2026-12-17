class_name Ink
extends RefCounted
## The game's look in one place. Night in an abandoned shrine: dark stone,
## mist, a warm lantern carried by the player, and glowing vermilion for
## omens (what the enemy is about to do).
## Also the shared drawing helpers: glow, hanko seals for spells, spell
## cards, the ensō of the ultimate, and the serif title font.

const BG := Color("#0b0d13")
const BG_HIGH := Color("#1a2130")
const PANEL := Color("#151922")
const PANEL_HIGH := Color("#1f2530")
const STONE := Color("#2c323e")
const STONE_EDGE := Color("#4b5465")
const STONE_SIDE := Color("#11141b")
const SHADOW := Color("#05060a")
const TEXT := Color("#ebe4d2")
const TEXT_DIM := Color("#8e8a80")
const VERMILION := Color("#e5432d")
const EMBER := Color("#ff7b4a")
const GOLD := Color("#e0ad4f")
const LANTERN := Color("#ffc76b")
const SPIRIT := Color("#86cfdc")
const FIRE := Color("#ff7a35")
const WATER := Color("#4aa6e8")
const STEAM := Color("#c9ced6")
const GOOD := Color("#8fcf86")

const ELEMENT := {&"fire": FIRE, &"water": WATER}

static var _title_font: Font


## Mincho serif (ships with macOS and iOS), so names and titles feel
## carved rather than typed; it also has the kanji for the home screen.
static func title_font() -> Font:
	if _title_font == null:
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["Hiragino Mincho ProN", "Hiragino Mincho Pro", "YuMincho", "Noto Serif CJK JP", "Songti SC", "serif"])
		font.font_weight = 600
		_title_font = font
	return _title_font


## The spell's colour: its element, or pale spirit blue when it has none.
static func spell_color(spell: SpellData) -> Color:
	return ELEMENT.get(spell.element, SPIRIT)


# --- Glow -----------------------------------------------------------------

## A soft round glow: stacked faint discs, brightest in the middle.
static func glow(ci: CanvasItem, c: Vector2, r: float, color: Color, strength := 1.0) -> void:
	for i in 12:
		var k := 1.0 - i / 12.0
		ci.draw_circle(c, r * k * k, Color(color, color.a * 0.045 * strength))


## A glowing outline: a wide faint pass under a thin bright one.
static func glow_line(ci: CanvasItem, points: PackedVector2Array, color: Color, width: float) -> void:
	ci.draw_polyline(points, Color(color, color.a * 0.12), width * 4.0, true)
	ci.draw_polyline(points, Color(color, color.a * 0.25), width * 2.0, true)
	ci.draw_polyline(points, color, width, true)


# --- Seals ----------------------------------------------------------------

## A hanko seal: a rounded square in the spell's colour, glowing, with a
## glyph for what the spell does, slightly tilted like a hand stamp.
static func draw_seal(ci: CanvasItem, center: Vector2, side: float, spell: SpellData, alpha := 1.0, tilt := -0.06) -> void:
	var color := Color(spell_color(spell), alpha)
	glow(ci, center, side * 0.95, color, 0.8 * alpha)
	ci.draw_set_transform(center, tilt, Vector2.ONE)
	var half := side / 2.0
	var box := StyleBoxFlat.new()
	box.bg_color = color.darkened(0.25)
	box.set_corner_radius_all(int(side * 0.16))
	box.border_color = color.lightened(0.25)
	box.set_border_width_all(int(maxf(1.0, side * 0.04)))
	ci.draw_style_box(box, Rect2(-half, -half, side, side))
	var inner := StyleBoxFlat.new()
	inner.draw_center = false
	inner.border_color = Color(TEXT, 0.35 * alpha)
	inner.set_border_width_all(int(maxf(1.0, side * 0.03)))
	inner.set_corner_radius_all(int(side * 0.1))
	ci.draw_style_box(inner, Rect2(-half, -half, side, side).grow(-side * 0.1))
	draw_glyph(ci, Vector2.ZERO, side * 0.5, spell, Color(TEXT, alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## What the spell does, as a tiny mark: a flame or a drop (single hit), a
## cluster (area), an arrow (push), a hop (jump), an ensō (ultimate).
static func draw_glyph(ci: CanvasItem, c: Vector2, s: float, spell: SpellData, color: Color) -> void:
	var w := maxf(2.0, s * 0.13)
	if not spell.charge.is_empty():
		draw_enso(ci, c, s * 0.62, color, w * 1.2, 0.0)
		return
	match spell.effect:
		SpellData.Effect.PUSH:
			ci.draw_line(c + Vector2(-s * 0.55, 0), c + Vector2(s * 0.45, 0), color, w, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.6, 0), c + Vector2(s * 0.2, -s * 0.35), c + Vector2(s * 0.2, s * 0.35)]), color)
			ci.draw_line(c + Vector2(-s * 0.55, -s * 0.4), c + Vector2(-s * 0.55, s * 0.4), color, w, true)
		SpellData.Effect.JUMP:
			ci.draw_arc(c + Vector2(0, s * 0.3), s * 0.55, PI * 1.05, PI * 1.95, 16, color, w, true)
			ci.draw_circle(c + Vector2(s * 0.52, s * 0.42), w * 0.9, color)
			ci.draw_circle(c + Vector2(-s * 0.52, s * 0.42), w * 0.6, color)
		_:
			if spell.area.size() > 1:
				for p in [Vector2(0, 0), Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
					ci.draw_circle(c + p * s * 0.4, s * 0.15, color)
			elif spell.element == &"water":
				var drop := PackedVector2Array([c + Vector2(0, -s * 0.6)])
				for i in 13:
					var a := PI * (i / 12.0)
					drop.append(c + Vector2(cos(a) * s * 0.38, s * 0.12 + sin(a) * s * 0.38))
				ci.draw_colored_polygon(drop, color)
			elif spell.element == &"fire":
				var flame := PackedVector2Array()
				for p in [Vector2(0, -0.7), Vector2(0.14, -0.22), Vector2(0.36, -0.42), Vector2(0.4, 0.12), Vector2(0.24, 0.45), Vector2(-0.24, 0.45), Vector2(-0.4, 0.12), Vector2(-0.34, -0.3), Vector2(-0.14, -0.12)]:
					flame.append(c + p * s)
				ci.draw_colored_polygon(flame, color)
			else:
				ci.draw_circle(c, s * 0.3, color)


## An ensō: one brush stroke circle, thick at the start, thinning out and
## left open. `fill` (0..1) draws only that much of it, for the
## ultimate's counter.
static func draw_enso(ci: CanvasItem, c: Vector2, r: float, color: Color, width: float, start := 0.0, fill := 1.0) -> void:
	var span := TAU * 0.9 * clampf(fill, 0.0, 1.0)
	if span <= 0.01:
		return
	var steps := 48
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in steps + 1:
		var t := float(i) / steps
		var a := start - PI / 2.0 + span * t
		var wobble := 1.0 + 0.03 * sin(t * 9.0)
		var thick := width * lerpf(1.3, 0.35, t * t) / 2.0
		var dir := Vector2.from_angle(a)
		outer.append(c + dir * (r * wobble + thick))
		inner.append(c + dir * (r * wobble - thick))
	inner.reverse()
	outer.append_array(inner)
	ci.draw_colored_polygon(outer, color)


# --- Cards ----------------------------------------------------------------

## A small spell card in dark lacquer with a thin gold edge: the glowing
## seal on top, the name in serif, mana as pale dots and the range.
## `note` replaces the bottom line (why it can't be cast); `dim` fades it.
## The ultimate is a black card with its ensō counter instead.
static func draw_card(ci: CanvasItem, rect: Rect2, spell: SpellData, _font: Font, note := "", dim := false, pips: Array[Dictionary] = [], glow_amount := 0.0) -> void:
	var font := title_font()
	var w := rect.size.x
	var h := rect.size.y
	var radius := int(w * 0.07)
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(SHADOW, 0.6)
	shadow.set_corner_radius_all(radius)
	shadow.shadow_color = Color(SHADOW, 0.5)
	shadow.shadow_size = int(w * 0.06)
	ci.draw_style_box(shadow, Rect2(rect.position + Vector2(0, w * 0.04), rect.size))
	var ultimate := not spell.charge.is_empty()
	var box := StyleBoxFlat.new()
	box.bg_color = (Color("#07080c") if ultimate else PANEL_HIGH).darkened(0.35 if dim else 0.0)
	box.set_corner_radius_all(radius)
	box.set_border_width_all(int(maxf(2.0, w * 0.018)))
	box.border_color = Color(GOLD, 0.35 if dim else (1.0 if glow_amount > 0.0 else 0.75))
	ci.draw_style_box(box, rect)
	# Inner frame and a faint top-down sheen, like lacquer.
	var sheen := StyleBoxFlat.new()
	sheen.bg_color = Color(TEXT, 0.035)
	sheen.set_corner_radius_all(radius)
	ci.draw_style_box(sheen, Rect2(rect.position + Vector2(w * 0.04, w * 0.04), Vector2(w * 0.92, h * 0.42)))
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.border_color = Color(GOLD, 0.22)
	frame.set_border_width_all(int(maxf(1.0, w * 0.008)))
	frame.set_corner_radius_all(int(radius * 0.6))
	ci.draw_style_box(frame, rect.grow(-w * 0.06))
	var alpha := 0.4 if dim else 1.0
	var c := rect.get_center()
	if ultimate:
		var enso_c := Vector2(c.x, rect.position.y + h * 0.36)
		var r := w * 0.27
		var filled := 0
		for pip in pips:
			filled += 1 if pip["filled"] else 0
		if glow_amount > 0.0:
			glow(ci, enso_c, r * 1.6, GOLD, glow_amount)
		draw_enso(ci, enso_c, r, Color(TEXT, 0.12), w * 0.06, 0.3)
		if pips.size() > 0:
			draw_enso(ci, enso_c, r, GOLD if glow_amount > 0.0 else Color(TEXT, 0.85), w * 0.06, 0.3, float(filled) / pips.size())
		var x := c.x - w * 0.14 * (pips.size() - 1) / 2.0
		for pip in pips:
			var pc: Color = ELEMENT.get(pip["element"], TEXT)
			var at := Vector2(x, enso_c.y)
			if pip["filled"]:
				glow(ci, at, w * 0.12, pc)
				ci.draw_circle(at, w * 0.05, pc)
			else:
				ci.draw_arc(at, w * 0.05, 0.0, TAU, 20, Color(pc, 0.7), maxf(1.5, w * 0.015), true)
			x += w * 0.14
	else:
		draw_seal(ci, Vector2(c.x, rect.position.y + h * 0.32), w * 0.4, spell, alpha)
	text_fit(ci, font, spell.display_name, Vector2(rect.position.x, rect.position.y + h * 0.7), w, w * 0.15, Color(TEXT, alpha))
	var bottom := rect.position.y + h * 0.88
	var small := ThemeDB.fallback_font
	if note != "":
		text_fit(ci, small, note, Vector2(rect.position.x, bottom), w, w * 0.11, VERMILION)
		return
	if ultimate:
		text_fit(ci, font, "Rite", Vector2(rect.position.x, bottom), w, w * 0.11, GOLD)
		return
	var dot_r := w * 0.035
	for i in spell.mana_cost:
		var at := Vector2(rect.position.x + w * 0.2 + i * dot_r * 2.8, bottom - dot_r * 1.2)
		ci.draw_circle(at, dot_r * 1.9, Color(SPIRIT, 0.15 * alpha))
		ci.draw_circle(at, dot_r, Color(SPIRIT, alpha))
	var range_text := spell.range_text()
	var fs := int(w * 0.1)
	var tw := small.get_string_size(range_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(small, Vector2(rect.end.x - w * 0.16 - tw, bottom), range_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(TEXT_DIM, alpha))


## Centred text on `baseline`, shrunk to fit `width`.
static func text_fit(ci: CanvasItem, font: Font, text: String, at: Vector2, width: float, font_size: float, color: Color) -> void:
	var room := width * 0.84
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size)).x
	if tw > room:
		font_size *= room / tw
	ci.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, int(font_size), color)


## Text with a dark halo, readable over the board.
static func text_halo(ci: CanvasItem, font: Font, at: Vector2, text: String, width: float, font_size: int, color: Color) -> void:
	ci.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, maxi(3, font_size / 4), Color(SHADOW, 0.9))
	ci.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)


static func ellipse(ci: CanvasItem, c: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 24:
		points.append(c + Vector2.from_angle(TAU * i / 24.0) * radii)
	ci.draw_colored_polygon(points, color)
