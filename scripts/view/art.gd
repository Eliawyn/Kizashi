extends RefCounted
## Illustrations livrées. Les textes, boutons et états restent hors image.

const ROOT: String = "res://assets/"

static var _cache: Dictionary = {}


static func texture(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var path: String = ROOT + id
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_cache[id] = tex
	return tex


static func exists(id: String) -> bool:
	return texture(id) != null


static func picture(id: String, height: float = 0.0) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = texture(id)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if height > 0.0:
		rect.custom_minimum_size = Vector2(0.0, height)
	return rect


static func cover(id: String) -> TextureRect:
	var rect: TextureRect = picture(id)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	return rect


## Rectangle destination qui garde le ratio, centré dans `box`.
static func fitted(tex: Texture2D, box: Rect2) -> Rect2:
	if tex == null:
		return box
	var src: Vector2 = tex.get_size()
	if src.x < 1.0 or src.y < 1.0 or box.size.x < 1.0 or box.size.y < 1.0:
		return box
	var scale: float = minf(box.size.x / src.x, box.size.y / src.y)
	var drawn: Vector2 = src * scale
	return Rect2(box.position + (box.size - drawn) * 0.5, drawn)
