extends RefCounted
## Placement des étiquettes, fonction pure. Les demandes arrivent par priorité décroissante.
## Une étiquette gênée est décalée, puis réduite à son icône ; jamais coupée par un bord.
## Elle évite aussi les silhouettes des autres unités tant qu'une place proche existe.

const GAP: float = 2.0


## Demande : {rect, small, owner} (rect souhaité, taille réduite, unité). Résultat : {rect, moved, reduced}.
## `faces` : silhouettes à dégager, par identifiant d'unité.
static func place(requests: Array[Dictionary], bounds: Rect2, faces: Dictionary = {}) -> Array[Dictionary]:
	var placed: Array[Rect2] = []
	var result: Array[Dictionary] = []
	for request: Dictionary in requests:
		var wanted: Rect2 = _inside(request["rect"], bounds)
		var kept: Array[Rect2] = placed.duplicate()
		for id: int in faces:
			if id != request.get("owner", -1):
				kept.append(faces[id])
		var spot: Dictionary = _search(wanted, kept, bounds, 0)
		if spot.is_empty():
			if faces.has(request.get("owner", -1)):
				kept.append(faces[request["owner"]])
			spot = _search(wanted, kept, bounds, 2)
		if spot.is_empty():
			spot = _search(wanted, placed, bounds, 3)
		if spot.is_empty():
			var small: Vector2 = request["small"]
			var center: Vector2 = wanted.get_center()
			spot = _search(_inside(Rect2(center - small * 0.5, small), bounds), placed, bounds, 6)
			if spot.is_empty():
				spot = {"rect": wanted}
			spot["reduced"] = true
		else:
			spot["reduced"] = false
		var rect: Rect2 = spot["rect"]
		spot["moved"] = rect.get_center().distance_to((request["rect"] as Rect2).get_center()) > 9.0
		placed.append(rect)
		result.append(spot)
	return result


static func _search(wanted: Rect2, placed: Array[Rect2], bounds: Rect2, rings: int) -> Dictionary:
	var step: Vector2 = Vector2(wanted.size.x * 0.5 + 6.0, wanted.size.y + GAP)
	for ring: int in range(rings + 1):
		for dir: Vector2 in ([Vector2.ZERO] if ring == 0 else [Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0),
				Vector2(1, -1), Vector2(-1, -1), Vector2(0, 1), Vector2(1, 1), Vector2(-1, 1)]):
			var rect: Rect2 = Rect2(wanted.position + dir * step * ring, wanted.size)
			if bounds.encloses(rect) and _free(rect, placed):
				return {"rect": rect}
	return {}


static func _free(rect: Rect2, placed: Array[Rect2]) -> bool:
	for other: Rect2 in placed:
		if rect.grow(GAP * 0.5).intersects(other):
			return false
	return true


static func _inside(rect: Rect2, bounds: Rect2) -> Rect2:
	var p: Vector2 = rect.position.clamp(bounds.position, (bounds.end - rect.size).max(bounds.position))
	return Rect2(p, rect.size)
