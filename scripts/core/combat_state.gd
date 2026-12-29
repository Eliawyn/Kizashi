extends RefCounted
## État complet et sérialisable d'un combat. Aucune règle ici, seulement des données.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")

const PLAYER: StringName = &"joueur"
const VICTORY: StringName = &"victoire"
const DEFEAT: StringName = &"defaite"

const FIRE: StringName = &"feu"
const WATER: StringName = &"eau"
const STEAM: StringName = &"vapeur"

const HERO_ID: int = 0
const GUARDIAN: StringName = &"gardien"
const BONUSES: Array[String] = ["ember_damage", "wave_range", "staff_damage", "staff_focus",
	"gust_range", "hook_damage", "menhir_damage", "rubble_damage", "blaze_damage",
	"frost_damage", "rain_range", "spores_turns", "room_shield", "wave_push", "hook_range", "hook_pull",
	"gust_push", "impact_bonus", "splash_bonus", "fracture", "s1", "s5",
	"v2", "v4", "p1", "p2", "p3", "p4", "p5", "m1", "m2", "m3", "m4", "m5",
	"s2", "s3", "s4", "s6", "h1", "h2", "a0", "a1", "a2", "a3", "t1", "t2", "t3", "t4", "w4"]
const DEFAULT_SPELLS: Array[StringName] = [&"braise", &"onde"]

var scenario: StringName = &""
var phase: StringName = PLAYER
var turn: int = 1
var ap: int = 3
var ap_max: int = 3
var used_spells: Array[StringName] = []
## Deux sorts équipés. Pas et Bâton restent toujours disponibles.
var spells: Array[StringName] = [&"braise", &"onde"]
## Le bonus de Bâton ne vaut que pour le premier coup du tour.
var staff_used: bool = false
## Bouclier de salle encore actif pendant le premier tour ennemi.
var room_shield: bool = false
var units: Array[UnitState] = []
## Vector2i -> StringName. Une case porte au plus un élément.
var terrain: Dictionary = {}
## Vector2i -> {kind, blocks_move, blocks_sight, destructible}
var obstacles: Dictionary = {}
## famille -> niveau 0 à 2
var knowledge: Dictionary = {}
## Bonus de run actifs pendant ce combat, parmi BONUSES. Vide à l'entraînement.
var bonus: Dictionary = {}
## Vagues à venir, dans l'ordre : [{family, units: [{id, kind, cell}]}]. Vide hors du Seuil.
var waves: Array[Dictionary] = []
## Nombre total de vagues, donc de sceaux du Gardien.
var waves_total: int = 0
## Identifiant de l'objectif de mission, ou -1.
var objective_id: int = -1
## Générateur réservé aux tirages futurs ; aucune règle du jalon A n'est aléatoire.
var rng_state: int = 0
## Incrémenté à chaque changement réel : une commande préparée avant est périmée.
var revision: int = 0
## Compteurs de talents et de tour. Clés courtes, valeurs entières.
var flags: Dictionary = {}
## Graine locale du placement, affectation initiale, vague en attente.
var spawn_seed: int = 0
var spawn_assign: Dictionary = {}
var wave_waiting: bool = false
var wave_waits: int = 0
var pending_cells: Array[Vector2i] = []
var visit: int = 0
## Graine de run utilisée pour dériver les placements. Isolée des récompenses.
var place_seed: int = 0
## Dernier rapport de tirage, pour le mode test. Non requis à la reprise.
var spawn_report: Dictionary = {}
var weapon: StringName = &"baton"
var steam_linger: Dictionary = {}
var wave2_spawned: bool = false
var guardian_open_announced: bool = false
var moved_ids: Array[int] = []
var p4_remain: int = 0


func clone() -> CombatState:
	var copy: CombatState = CombatState.new()
	copy.scenario = scenario
	copy.phase = phase
	copy.turn = turn
	copy.ap = ap
	copy.ap_max = ap_max
	copy.used_spells = used_spells.duplicate()
	copy.spells = spells.duplicate()
	copy.staff_used = staff_used
	copy.room_shield = room_shield
	for u: UnitState in units:
		copy.units.append(u.clone())
	copy.terrain = terrain.duplicate(true)
	copy.obstacles = obstacles.duplicate(true)
	copy.knowledge = knowledge.duplicate(true)
	copy.bonus = bonus.duplicate()
	copy.waves = waves.duplicate(true)
	copy.waves_total = waves_total
	copy.objective_id = objective_id
	copy.rng_state = rng_state
	copy.revision = revision
	copy.flags = flags.duplicate()
	copy.spawn_seed = spawn_seed
	copy.spawn_assign = spawn_assign.duplicate()
	copy.wave_waiting = wave_waiting
	copy.wave_waits = wave_waits
	copy.pending_cells = pending_cells.duplicate()
	copy.visit = visit
	copy.place_seed = place_seed
	copy.spawn_report = spawn_report.duplicate(true)
	copy.weapon = weapon
	copy.steam_linger = steam_linger.duplicate()
	copy.wave2_spawned = wave2_spawned
	copy.guardian_open_announced = guardian_open_announced
	copy.moved_ids = moved_ids.duplicate()
	copy.p4_remain = p4_remain
	return copy


func unit(id: int) -> UnitState:
	for u: UnitState in units:
		if u.id == id:
			return u
	return null


func hero() -> UnitState:
	return unit(HERO_ID)


func unit_at(cell: Vector2i) -> UnitState:
	for u: UnitState in units:
		if u.cell == cell and u.hp > 0:
			return u
	return null


func enemies() -> Array[UnitState]:
	var list: Array[UnitState] = []
	for u: UnitState in units:
		if u.team == UnitState.TEAM_ENEMY and u.hp > 0:
			list.append(u)
	list.sort_custom(func(a: UnitState, b: UnitState) -> bool: return a.id < b.id)
	return list


## Ennemis qui comptent dans une vague : tous sauf le Gardien.
func minions() -> Array[UnitState]:
	return enemies().filter(func(u: UnitState) -> bool: return u.kind != GUARDIAN)


## Sceaux intacts : un par vague pas encore vaincue.
func seals_left() -> int:
	return waves.size() + (1 if waves_total > 0 and not minions().is_empty() else 0)


func is_sealed(u: UnitState) -> bool:
	return u.kind == GUARDIAN and seals_left() > 0


## Numéro de la vague en cours, de 1 à waves_total. 0 hors du Seuil ou Gardien ouvert.
func current_wave() -> int:
	if seals_left() == 0:
		return 0
	return waves_total - seals_left() + 1


func bonus_of(key: String) -> int:
	return int(bonus.get(key, 0))


func flag(key: String) -> int:
	return int(flags.get(key, 0))


func set_flag(key: String, value: int) -> void:
	if value == 0:
		flags.erase(key)
	else:
		flags[key] = value


func reset_turn_flags() -> void:
	for key: String in ["m1_cells", "m3", "m4_ap", "m4", "p2", "p3", "p5_turn", "s3_id", "s4",
			"fracture_used", "gel_paid", "h1", "h2", "a0", "a1_steam", "a1_tree", "a1_hook", "a3", "w4"]:
		flags.erase(key)
	bonus.erase("fracture_used")
	moved_ids.clear()
	p4_remain = 0


## Nom court, avec la case quand plusieurs ennemis portent le même.
func short_name(id: int) -> String:
	var named: UnitState = unit(id)
	if named == null:
		return ""
	for other: UnitState in enemies():
		if other.id != id and other.kind == named.kind:
			return "%s %s" % [named.short_name(), IsoGrid.cell_name(named.cell)]
	return named.short_name()


func is_over() -> bool:
	return phase != PLAYER


func knowledge_of(family: StringName) -> int:
	return int(knowledge.get(family, 2))


func to_dict() -> Dictionary:
	var unit_list: Array[Dictionary] = []
	for u: UnitState in units:
		unit_list.append(u.to_dict())
	var spells_used: Array[String] = []
	for s: StringName in used_spells:
		spells_used.append(String(s))
	var equipped: Array[String] = []
	for s: StringName in spells:
		equipped.append(String(s))
	var ground: Array[Dictionary] = []
	for cell: Vector2i in _sorted_cells(terrain):
		ground.append({"cell": [cell.x, cell.y], "kind": String(terrain[cell])})
	var blocks: Array[Dictionary] = []
	for cell: Vector2i in _sorted_cells(obstacles):
		var o: Dictionary = obstacles[cell]
		var block: Dictionary = {
			"cell": [cell.x, cell.y], "kind": String(o["kind"]),
			"blocks_move": o["blocks_move"], "blocks_sight": o["blocks_sight"],
			"destructible": o["destructible"],
		}
		if o.has("hp"):
			block["hp"] = int(o["hp"])
			block["hp_max"] = int(o.get("hp_max", o["hp"]))
		blocks.append(block)
	var known: Dictionary = {}
	for family: StringName in knowledge:
		known[String(family)] = int(knowledge[family])
	var extra: Dictionary = {}
	for key: String in BONUSES:
		extra[key] = bonus_of(key)
	var coming: Array[Dictionary] = []
	for wave: Dictionary in waves:
		var list: Array[Dictionary] = []
		for entry: Dictionary in wave["units"]:
			var spot: Vector2i = entry["cell"]
			list.append({"id": entry["id"], "kind": String(entry["kind"]), "cell": [spot.x, spot.y]})
		coming.append({"family": String(wave["family"]), "units": list})
	return {
		"bonus": extra, "waves": coming, "waves_total": waves_total,
		"scenario": String(scenario), "phase": String(phase), "turn": turn,
		"ap": ap, "ap_max": ap_max, "used_spells": spells_used, "spells": equipped,
		"staff_used": staff_used, "room_shield": room_shield, "units": unit_list,
		"terrain": ground, "obstacles": blocks, "knowledge": known,
		"objective_id": objective_id, "rng_state": str(rng_state), "revision": revision,
		"flags": flags.duplicate(), "spawn_seed": str(spawn_seed), "spawn_assign": spawn_assign.duplicate(),
		"wave_waiting": wave_waiting, "wave_waits": wave_waits, "visit": visit,
		"pending_cells": _pending_list(), "place_seed": str(place_seed),
		"weapon": String(weapon), "wave2_spawned": wave2_spawned,
		"guardian_open_announced": guardian_open_announced, "moved_ids": moved_ids.duplicate(),
		"p4_remain": p4_remain, "steam_linger": _linger_list(),
	}


func _linger_list() -> Array:
	var list: Array = []
	for cell: Vector2i in _sorted_cells(steam_linger):
		list.append({"cell": [cell.x, cell.y], "left": int(steam_linger[cell])})
	return list


func _pending_list() -> Array:
	var list: Array = []
	for cell: Vector2i in pending_cells:
		list.append([cell.x, cell.y])
	return list


## Empreinte stable, pour comparer deux états dans les tests et à la résolution.
func fingerprint() -> String:
	return JSON.stringify(to_dict(), "", true)


static func _sorted_cells(source: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in source:
		cells.append(cell)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return IsoGrid.reading_index(a) < IsoGrid.reading_index(b))
	return cells


## Reconstruit un état, ou renvoie null si la moindre donnée est incohérente.
static func from_dict(data: Dictionary) -> CombatState:
	for key: String in ["scenario", "phase", "turn", "ap", "ap_max", "used_spells", "units",
			"terrain", "obstacles", "knowledge", "objective_id", "rng_state", "revision", "bonus", "waves", "waves_total"]:
		if not data.has(key):
			return null
	for key: String in ["turn", "ap", "ap_max", "objective_id", "revision", "waves_total"]:
		if not is_whole(data[key]):
			return null
	for key: String in ["used_spells", "units", "terrain", "obstacles", "waves"]:
		if not data[key] is Array:
			return null
	if not (data["scenario"] is String and data["phase"] is String and data["rng_state"] is String):
		return null
	if not data["knowledge"] is Dictionary or not data["bonus"] is Dictionary:
		return null
	var s: CombatState = CombatState.new()
	s.scenario = StringName(str(data["scenario"]))
	s.phase = StringName(str(data["phase"]))
	s.turn = int(data["turn"])
	s.ap = int(data["ap"])
	s.ap_max = int(data["ap_max"])
	s.objective_id = int(data["objective_id"])
	s.rng_state = str(data["rng_state"]).to_int()
	s.revision = int(data["revision"])
	if not s.phase in [PLAYER, VICTORY, DEFEAT]:
		return null
	if s.turn < 1 or s.ap_max < 1 or s.ap < 0 or s.ap > s.ap_max or s.revision < 0:
		return null
	for spell: Variant in data["used_spells"]:
		if not spell is String or not str(spell) in ["braise", "onde", "rafale", "grappin",
				"menhir", "eboulis", "brasier", "spores", "givre", "averse"]:
			return null
		s.used_spells.append(StringName(str(spell)))
	if data.has("spells"):
		if not data["spells"] is Array or (data["spells"] as Array).size() < 2 \
				or (data["spells"] as Array).size() > 3:
			return null
		s.spells.clear()
		for spell: Variant in data["spells"]:
			if not spell is String or not str(spell) in ["braise", "onde", "rafale", "grappin",
					"menhir", "eboulis", "brasier", "spores", "givre", "averse"] \
					or StringName(str(spell)) in s.spells:
				return null
			s.spells.append(StringName(str(spell)))
	if data.get("staff_used") is bool:
		s.staff_used = data["staff_used"]
	if data.get("room_shield") is bool:
		s.room_shield = data["room_shield"]
	for entry: Variant in data["obstacles"]:
		var cell: Vector2i = _read_cell(entry)
		if cell == IsoGrid.INVALID or s.obstacles.has(cell):
			return null
		var o: Dictionary = entry
		for flag: String in ["blocks_move", "blocks_sight", "destructible"]:
			if not o.get(flag) is bool:
				return null
		var block: Dictionary = {
			"kind": StringName(str(o.get("kind", "rocher"))), "blocks_move": bool(o["blocks_move"]),
			"blocks_sight": bool(o["blocks_sight"]), "destructible": bool(o["destructible"]),
		}
		if is_whole(o.get("hp", null)):
			block["hp"] = int(o["hp"])
			block["hp_max"] = int(o.get("hp_max", o["hp"]))
		s.obstacles[cell] = block
	for entry: Variant in data["terrain"]:
		var cell: Vector2i = _read_cell(entry)
		if cell == IsoGrid.INVALID or s.terrain.has(cell):
			return null
		var element: StringName = StringName(str((entry as Dictionary).get("kind", "")))
		if not element in [FIRE, WATER, STEAM]:
			return null
		s.terrain[cell] = element
	for family: Variant in data["knowledge"]:
		var level: Variant = data["knowledge"][family]
		if not is_whole(level) or int(level) < 0 or int(level) > 2:
			return null
		s.knowledge[StringName(str(family))] = int(level)
	for key: Variant in data["bonus"]:
		if not key in BONUSES or not is_whole(data["bonus"][key]) or int(data["bonus"][key]) < 0:
			return null
		if int(data["bonus"][key]) > 0:
			s.bonus[key] = int(data["bonus"][key])
	s.waves_total = int(data["waves_total"])
	if not _read_units(s, data["units"]) or not _read_waves(s, data["waves"]):
		return null
	if data.get("flags") is Dictionary:
		for key: Variant in data["flags"]:
			if is_whole(data["flags"][key]):
				s.flags[str(key)] = int(data["flags"][key])
	if data.get("spawn_seed") is String:
		s.spawn_seed = str(data["spawn_seed"]).to_int()
	if data.get("spawn_assign") is Dictionary:
		s.spawn_assign = (data["spawn_assign"] as Dictionary).duplicate()
	if data.get("wave_waiting") is bool:
		s.wave_waiting = data["wave_waiting"]
	if is_whole(data.get("wave_waits", 0)):
		s.wave_waits = int(data.get("wave_waits", 0))
	if is_whole(data.get("visit", 0)):
		s.visit = int(data.get("visit", 0))
	if data.get("place_seed") is String:
		s.place_seed = str(data["place_seed"]).to_int()
	elif is_whole(data.get("place_seed", 0)):
		s.place_seed = int(data.get("place_seed", 0))
	if data.get("pending_cells") is Array:
		for raw: Variant in data["pending_cells"]:
			if raw is Array and (raw as Array).size() == 2:
				s.pending_cells.append(Vector2i(int(raw[0]), int(raw[1])))
	if data.get("weapon") is String and StringName(str(data["weapon"])) in [&"baton", &"katana", &"naginata", &"maillet"]:
		s.weapon = StringName(str(data["weapon"]))
	if data.get("wave2_spawned") is bool:
		s.wave2_spawned = data["wave2_spawned"]
	if data.get("guardian_open_announced") is bool:
		s.guardian_open_announced = data["guardian_open_announced"]
	if data.get("moved_ids") is Array:
		for raw: Variant in data["moved_ids"]:
			if is_whole(raw):
				s.moved_ids.append(int(raw))
	if is_whole(data.get("p4_remain", 0)):
		s.p4_remain = int(data.get("p4_remain", 0))
	if data.get("steam_linger") is Array:
		for entry: Variant in data["steam_linger"]:
			var cell: Vector2i = _read_cell(entry)
			if cell != IsoGrid.INVALID and is_whole((entry as Dictionary).get("left")):
				s.steam_linger[cell] = int(entry["left"])
	return s


static func _read_waves(s: CombatState, list: Array) -> bool:
	if s.waves_total < 0 or list.size() > s.waves_total:
		return false
	var ids: Array[int] = []
	for wave: Variant in list:
		if not wave is Dictionary or not (wave as Dictionary).get("units") is Array or (wave["units"] as Array).is_empty():
			return false
		var units_read: Array[Dictionary] = []
		for entry: Variant in wave["units"]:
			var cell: Vector2i = _read_cell(entry)
			if cell == IsoGrid.INVALID or not is_whole((entry as Dictionary).get("id")):
				return false
			var id: int = int(entry["id"])
			var kind: StringName = StringName(str(entry.get("kind", "")))
			if id in ids or s.unit(id) != null or not kind in UnitState.KINDS:
				return false
			ids.append(id)
			units_read.append({"id": id, "kind": kind, "cell": cell})
		s.waves.append({"family": StringName(str(wave.get("family", ""))), "units": units_read})
	# Un combat à sceaux contient un Gardien, vivant tant que le combat dure.
	if s.waves_total > 0 and s.phase != VICTORY:
		return s.enemies().any(func(u: UnitState) -> bool: return u.kind == GUARDIAN)
	return s.waves.is_empty()


static func _read_units(s: CombatState, list: Array) -> bool:
	for entry: Variant in list:
		var cell: Vector2i = _read_cell(entry)
		if cell == IsoGrid.INVALID:
			return false
		var d: Dictionary = entry
		for key: String in ["id", "team", "hp", "hp_max", "res_phys", "res_mag", "shield", "shield_from"]:
			if not is_whole(d.get(key)):
				return false
		var u: UnitState = UnitState.new()
		u.id = int(d["id"])
		u.kind = StringName(str(d.get("kind", "")))
		u.team = int(d["team"])
		u.family = StringName(str(d.get("family", "")))
		u.cell = cell
		u.hp = int(d["hp"])
		u.hp_max = int(d["hp_max"])
		u.res_phys = int(d["res_phys"])
		u.res_mag = int(d["res_mag"])
		u.shield = int(d["shield"])
		u.shield_from = int(d["shield_from"])
		if u.shield < 0 or (u.shield > 0) != (u.shield_from >= 0 or u.shield_from == -2):
			return false
		if d.get("mark") != null and d["mark"] is Array and (d["mark"] as Array).size() == 2 \
				and is_whole(d["mark"][0]) and is_whole(d["mark"][1]):
			u.mark = Vector2i(int(d["mark"][0]), int(d["mark"][1]))
		else:
			return false
		if u.mark != IsoGrid.INVALID and not IsoGrid.in_grid(u.mark):
			return false
		if d.has("mark_kind"):
			u.mark_kind = StringName(str(d["mark_kind"]))
		if d.get("mark_cells") is Array:
			for raw: Variant in d["mark_cells"]:
				if not raw is Array or (raw as Array).size() != 2 or not is_whole(raw[0]) or not is_whole(raw[1]):
					return false
				var marked: Vector2i = Vector2i(int(raw[0]), int(raw[1]))
				if not IsoGrid.in_grid(marked):
					return false
				u.mark_cells.append(marked)
		if CombatState.is_whole(d.get("delay", 0)):
			u.delay = int(d.get("delay", 0))
		if CombatState.is_whole(d.get("pattern", 0)):
			u.pattern = int(d.get("pattern", 0))
		if CombatState.is_whole(d.get("mp", 0)):
			u.mp = int(d.get("mp", 0))
		if CombatState.is_whole(d.get("mp_max", 0)):
			u.mp_max = int(d.get("mp_max", 0))
		if d.get("cooldown") is Dictionary:
			u.cooldown = (d["cooldown"] as Dictionary).duplicate()
		if CombatState.is_whole(d.get("burn", 0)):
			u.burn = int(d.get("burn", 0))
		if CombatState.is_whole(d.get("burn_left", 0)):
			u.burn_left = int(d.get("burn_left", 0))
		elif u.burn > 0:
			u.burn_left = 1
		if CombatState.is_whole(d.get("poison", 0)):
			u.poison = int(d.get("poison", 0))
		if CombatState.is_whole(d.get("poison_left", 0)):
			u.poison_left = int(d.get("poison_left", 0))
		if CombatState.is_whole(d.get("freeze", 0)):
			u.freeze = int(d.get("freeze", 0))
		if CombatState.is_whole(d.get("freeze_left", 0)):
			u.freeze_left = int(d.get("freeze_left", 0))
		if CombatState.is_whole(d.get("armor", 0)):
			u.armor = int(d.get("armor", 0))
		if CombatState.is_whole(d.get("status_source", -1)):
			u.status_source = int(d.get("status_source", -1))
		if CombatState.is_whole(d.get("status_tick", -1)):
			u.status_tick = int(d.get("status_tick", -1))
		if d.get("status_phase") is String:
			u.status_phase = StringName(str(d["status_phase"]))
		if d.get("charge_from") is Array and (d["charge_from"] as Array).size() == 2:
			u.charge_from = Vector2i(int(d["charge_from"][0]), int(d["charge_from"][1]))
		if d.get("extra_cells") is Array:
			for raw: Variant in d["extra_cells"]:
				if raw is Array and (raw as Array).size() == 2:
					u.extra_cells.append(Vector2i(int(raw[0]), int(raw[1])))
		if d.get("prev_cell") is Array and (d["prev_cell"] as Array).size() == 2 \
				and is_whole(d["prev_cell"][0]) and is_whole(d["prev_cell"][1]):
			u.prev_cell = Vector2i(int(d["prev_cell"][0]), int(d["prev_cell"][1]))
		if not u.kind in UnitState.KINDS or not u.team in [UnitState.TEAM_HERO, UnitState.TEAM_ENEMY]:
			return false
		if u.hp < 0 or u.hp > u.hp_max or s.unit(u.id) != null or s.unit_at(cell) != null:
			return false
		if s.obstacles.has(cell) and bool(s.obstacles[cell]["blocks_move"]):
			return false
		if u.hp == 0 and u.id != HERO_ID:
			return false
		s.units.append(u)
	var h: UnitState = s.hero()
	if h == null:
		return false
	var expected: StringName = PLAYER
	if h.hp == 0:
		expected = DEFEAT
	elif s.enemies().is_empty() or (s.waves_total > 0 and s.unit(9) == null):
		expected = VICTORY
	return s.phase == expected


static func is_whole(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and floorf(value) == value)


static func _read_cell(entry: Variant) -> Vector2i:
	if not entry is Dictionary:
		return IsoGrid.INVALID
	var raw: Variant = (entry as Dictionary).get("cell")
	if not raw is Array or (raw as Array).size() != 2 or not is_whole(raw[0]) or not is_whole(raw[1]):
		return IsoGrid.INVALID
	var cell: Vector2i = Vector2i(int(raw[0]), int(raw[1]))
	return cell if IsoGrid.in_grid(cell) else IsoGrid.INVALID
