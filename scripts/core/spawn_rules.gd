extends RefCounted
## Tirage local des départs ennemis, validation d'ouverture et repli historique.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const Rules := preload("res://scripts/core/combat_rules.gd")
const Scenarios := preload("res://scripts/core/scenarios.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")

const MAX_ENUM: int = 720


static func local_seed(run_seed: int, place: StringName, room: int, visit: int, wave: int) -> int:
	return hash("%d/%s/%d/%d/%d" % [run_seed, place, room, visit, wave])


static func validate_lists() -> Array[String]:
	var issues: Array[String] = []
	var Dungeons = load("res://scripts/core/dungeons.gd")
	for place: StringName in Dungeons.ROOMS:
		var rooms: Array = Dungeons.ROOMS[place]
		for room: int in range(rooms.size()):
			var map: Dictionary = rooms[room]
			var starts: Array = map.get("starts", [])
			issues.append_array(_check_list(place, room, map, starts, map.get("spots", [])))
	return issues


static func _check_list(place: StringName, room: int, map: Dictionary, starts: Array, spots: Array) -> Array[String]:
	var issues: Array[String] = []
	var seen: Dictionary = {}
	if starts.size() < spots.size():
		issues.append("%s %d : liste trop courte" % [place, room + 1])
	for name: String in starts:
		var cell: Vector2i = IsoGrid.parse_cell(name)
		if not IsoGrid.in_grid(cell):
			issues.append("%s %d : %s hors grille" % [place, room + 1, name])
		if seen.has(cell):
			issues.append("%s %d : doublon %s" % [place, room + 1, name])
		seen[cell] = true
		if name in map.get("rocks", []):
			issues.append("%s %d : %s est un rocher" % [place, room + 1, name])
		if name == str(map.get("hero", "")) or name == str(map.get("guardian", "")):
			issues.append("%s %d : %s est réservée" % [place, room + 1, name])
	return issues


static func assign_room(s: CombatState, place: StringName, room: int, seed: int, visit: int,
		wave: int, units: Array[Dictionary], historical: Array) -> Array[Dictionary]:
	var Dungeons = load("res://scripts/core/dungeons.gd")
	var map: Dictionary = Dungeons.ROOMS[place][mini(room, Dungeons.room_count(place) - 1)]
	var starts: Array[Vector2i] = _cells(map.get("starts", []))
	s.spawn_seed = local_seed(seed, place, room, visit, wave)
	s.pending_cells = starts.duplicate()
	var report: Dictionary = choose(s, units, starts, historical, s.spawn_seed, true)
	s.spawn_assign = report.get("assign", {})
	s.spawn_report = report
	var placed: Array[Dictionary] = report.get("placed", [])
	if placed.is_empty():
		placed = _historical(units, historical)
	return placed


static func choose(s: CombatState, units: Array[Dictionary], starts: Array[Vector2i],
		historical: Array, seed: int, check_opening: bool, calendar: bool = false) -> Dictionary:
	var free: Array[Vector2i] = _free_starts(s, starts)
	var ordered: Array[Dictionary] = units.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))
	var assignments: Array = _assignments(ordered.size(), free)
	_shuffle(assignments, seed)
	var rejected: Array[String] = []
	var valid: int = 0
	var picked: Array[Dictionary] = []
	for combo: Array in assignments:
		var placed: Array[Dictionary] = _bind(ordered, combo)
		var reason: String = _reject(s, placed, check_opening)
		if reason == "":
			valid += 1
			if picked.is_empty():
				picked = placed
				break
		else:
			rejected.append(reason)
	if picked.is_empty() and calendar:
		for combo: Array in assignments:
			var placed: Array[Dictionary] = _bind(ordered, combo)
			if _reject(s, placed, false, true) == "":
				picked = placed
				break
	if picked.is_empty():
		var fallback: Array[Dictionary] = _historical(ordered, historical)
		if _reject(s, fallback, check_opening) == "":
			picked = fallback
		elif calendar and _reject(s, fallback, false, true) == "":
			picked = fallback
		elif OS.is_debug_build():
			push_warning("Placement impossible %s graine %d : %s" % [s.scenario, seed, ", ".join(rejected.slice(0, 6))])
	var assign: Dictionary = {}
	for entry: Dictionary in picked:
		assign[str(entry["id"])] = entry["cell"]
	return {"placed": picked, "assign": assign, "valid": valid, "rejected": rejected, "free": free}


static func place_wave(s: CombatState, events: Array[Dictionary]) -> bool:
	if s.waves.is_empty():
		return true
	var wave: Dictionary = s.waves[0]
	var units: Array[Dictionary] = []
	for entry: Dictionary in wave["units"]:
		units.append(entry)
	var historical: Array = []
	for entry: Dictionary in units:
		historical.append([entry["kind"], IsoGrid.cell_name(entry["cell"])])
	var starts: Array[Vector2i] = s.pending_cells.duplicate()
	if starts.is_empty():
		starts = _threshold_starts()
	var wave_index: int = s.waves_total - s.waves.size() + 1
	var seed: int = local_seed(s.place_seed, StringName(str(s.scenario).get_slice("_", 0)),
		maxi(0, int(str(s.scenario).get_slice("_", 1)) - 1), s.visit, wave_index)
	s.spawn_seed = seed
	var saved_ap: int = s.ap
	s.ap = s.ap_max
	var report: Dictionary = choose(s, units, starts, historical, seed, true, s.turn >= 5)
	s.ap = saved_ap
	s.spawn_report = report
	var placed: Array[Dictionary] = report.get("placed", [])
	if placed.is_empty():
		s.pending_cells = starts
		return false
	s.waves.pop_front()
	for entry: Dictionary in placed:
		var u: UnitState = Scenarios.make_unit(entry["id"], entry["kind"], entry["cell"])
		s.units.append(u)
		events.append({"type": &"spawn", "unit": u.id, "kind": u.kind, "cell": u.cell, "hp": u.hp,
			"wave": s.waves_total - s.waves.size()})
	s.spawn_assign = report.get("assign", {})
	return true


static func opening_ok(s: CombatState) -> bool:
	var Planner = load("res://scripts/core/enemy_planner.gd")
	if _survives(s, Planner):
		return true
	var hero: UnitState = s.hero()
	for i: int in range(IsoGrid.COLS * IsoGrid.ROWS):
		var cell: Vector2i = Vector2i(i % IsoGrid.COLS, i / IsoGrid.COLS)
		if cell == hero.cell or not Rules.is_walkable(s, cell):
			continue
		if IsoGrid.manhattan(hero.cell, cell) > s.ap:
			continue
		var goals: Array[Vector2i] = [cell]
		var path: Array[Vector2i] = Rules.path_to(s, hero.cell, goals)
		if path.is_empty() or path.size() > s.ap:
			continue
		var copy: CombatState = s.clone()
		copy.hero().cell = cell
		copy.ap -= path.size()
		copy.revision += 1
		if _survives(copy, Planner):
			return true
	for skill: StringName in [CombatCommandMove(), &"baton", &"braise", &"onde", &"rafale", &"grappin"]:
		for cell: Vector2i in Rules.valid_cells(s, skill):
			var copy: CombatState = s.clone()
			var Command := load("res://scripts/core/combat_command.gd")
			if Rules.execute(copy, Command.make(skill, cell, copy.revision)).is_empty():
				continue
			if _survives(copy, Planner):
				return true
	return false


static func CombatCommandMove() -> StringName:
	return &"pas"


static func _survives(s: CombatState, Planner) -> bool:
	var before: int = s.hero().hp
	var forecast = Planner.forecast(s, false)
	return forecast.state.hero().hp >= before


static func _reject(s: CombatState, placed: Array[Dictionary], check_opening: bool,
		need_link: bool = false) -> String:
	if placed.is_empty():
		return "aucune affectation"
	var seen: Dictionary = {}
	for entry: Dictionary in placed:
		var cell: Vector2i = entry["cell"]
		if not IsoGrid.in_grid(cell):
			return "hors grille"
		if seen.has(cell) or s.unit_at(cell) != null:
			return "case occupée"
		if s.obstacles.has(cell) and bool(s.obstacles[cell]["blocks_move"]):
			return "rocher"
		seen[cell] = true
	if not check_opening and not need_link:
		return ""
	var copy: CombatState = s.clone()
	for entry: Dictionary in placed:
		if copy.unit(int(entry["id"])) == null:
			copy.units.append(Scenarios.make_unit(entry["id"], entry["kind"], entry["cell"]))
		else:
			copy.unit(int(entry["id"])).cell = entry["cell"]
	if not _connected(copy):
		return "ennemi enfermé"
	if check_opening and not opening_ok(copy):
		return "ouverture sans réponse sûre"
	if need_link and not _has_response(copy):
		return "aucune réponse aux renforts"
	return ""


static func _has_response(s: CombatState) -> bool:
	var hero: UnitState = s.hero()
	if hero == null or hero.hp <= 0:
		return false
	var copy: CombatState = s.clone()
	copy.ap = copy.ap_max
	for skill: StringName in copy.spells:
		if not Rules.valid_cells(copy, skill).is_empty():
			return true
	return not Rules.valid_cells(copy, CombatCommand.STAFF).is_empty() \
		or not Rules.valid_cells(copy, CombatCommand.MOVE).is_empty()


static func _free_starts(s: CombatState, starts: Array[Vector2i]) -> Array[Vector2i]:
	var free: Array[Vector2i] = []
	for cell: Vector2i in starts:
		if s.unit_at(cell) != null:
			continue
		if s.obstacles.has(cell) and bool(s.obstacles[cell]["blocks_move"]):
			continue
		free.append(cell)
	free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return IsoGrid.reading_index(a) < IsoGrid.reading_index(b))
	return free


static func _assignments(count: int, cells: Array[Vector2i]) -> Array:
	var result: Array = []
	if count <= 0 or cells.size() < count:
		return result
	_permute(cells, count, [], {}, result)
	return result


static func _permute(cells: Array[Vector2i], count: int, current: Array, used: Dictionary, result: Array) -> void:
	if result.size() >= MAX_ENUM:
		return
	if current.size() == count:
		result.append(current.duplicate())
		return
	for cell: Vector2i in cells:
		if used.has(cell):
			continue
		used[cell] = true
		current.append(cell)
		_permute(cells, count, current, used, result)
		current.pop_back()
		used.erase(cell)


static func _shuffle(list: Array, seed: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	for i: int in range(list.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = list[i]
		list[i] = list[j]
		list[j] = tmp


static func _bind(units: Array[Dictionary], cells: Array) -> Array[Dictionary]:
	var placed: Array[Dictionary] = []
	for i: int in range(units.size()):
		var entry: Dictionary = units[i].duplicate()
		entry["cell"] = cells[i]
		placed.append(entry)
	return placed


static func _historical(units: Array[Dictionary], historical: Array) -> Array[Dictionary]:
	var placed: Array[Dictionary] = []
	for i: int in range(units.size()):
		var entry: Dictionary = units[i].duplicate()
		if i < historical.size():
			var spot: Variant = historical[i]
			if spot is Array:
				entry["cell"] = IsoGrid.parse_cell(str(spot[1] if (spot as Array).size() > 1 else spot[0]))
			elif spot is Vector2i:
				entry["cell"] = spot
		placed.append(entry)
	return placed


static func _cells(names: Array) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for name: Variant in names:
		cells.append(IsoGrid.parse_cell(str(name)))
	return cells


static func _threshold_starts() -> Array[Vector2i]:
	var Dungeons = load("res://scripts/core/dungeons.gd")
	return _cells(Dungeons.ROOMS[Dungeons.THRESHOLD][0].get("starts", []))


static func _connected(s: CombatState) -> bool:
	var hero: UnitState = s.hero()
	if hero == null:
		return false
	var seen: Dictionary = {hero.cell: true}
	var queue: Array[Vector2i] = [hero.cell]
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for dir: Vector2i in Rules.DIRECTIONS:
			var next: Vector2i = cell + dir
			if seen.has(next) or not IsoGrid.in_grid(next):
				continue
			if s.obstacles.has(next) and bool(s.obstacles[next]["blocks_move"]):
				continue
			seen[next] = true
			queue.append(next)
	for u: UnitState in s.enemies():
		if u.kind == CombatState.GUARDIAN:
			continue
		if not seen.has(u.cell):
			return false
	return true


static func count_injective(enemy_count: int, cell_count: int) -> int:
	var n: int = 1
	for i: int in range(enemy_count):
		n *= cell_count - i
	return n
