extends RefCounted
## Cartes fixes, en notation colonne-ligne. L'identifiant d'une unité est son rang d'activation.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")

const LEARNING: StringName = &"apprentissage"
const REINFORCED: StringName = &"renforts"
const DIAGNOSTIC: StringName = &"diagnostic"
const DIAGNOSTIC_OPEN: StringName = &"diagnostic_sans_cloche"
const FAMILY_KILN: StringName = &"four"
const FAMILY_MARSH: StringName = &"marais"
const FAMILY_THRESHOLD: StringName = &"seuil"
const FAMILIES: Dictionary = {
	FAMILY_KILN: [&"bec", &"cloche", &"encensoir"],
	FAMILY_MARSH: [&"crabe", &"heron", &"lotus"],
	FAMILY_THRESHOLD: [&"gardien"],
}

const ROCKS: Array[String] = ["B3", "C4", "E6", "F7"]

const MAPS: Dictionary = {
	LEARNING: {
		"title": "Apprentissage", "note": "Un Bec de braise",
		"hero": "D8", "fire": ["D5"], "rocks": ROCKS,
		"enemies": [[&"bec", "D2"]],
	},
	REINFORCED: {
		"title": "Renforts", "note": "Bec, Cloche-bélier, Encensoir",
		"hero": "D8", "fire": ["D5"], "rocks": ROCKS,
		"enemies": [[&"bec", "D2"], [&"cloche", "B6"], [&"encensoir", "F2"]],
	},
	DIAGNOSTIC: {
		"title": "Diagnostic", "note": "La Cloche coupe le tir de D2",
		"hero": "D8", "fire": ["D5"], "rocks": ROCKS,
		"enemies": [[&"bec", "D2"], [&"bec", "G8"], [&"cloche", "D6"], [&"encensoir", "F2"]],
	},
	DIAGNOSTIC_OPEN: {
		"title": "Diagnostic sans Cloche", "note": "Deux tirs convergent en D8",
		"hero": "D8", "fire": ["D5"], "rocks": ROCKS,
		"enemies": [[&"bec", "D2"], [&"bec", "G8"], [&"encensoir", "F2"]],
	},
}


static func build(scenario: StringName, ap: int = 0, knowledge_level: int = 2) -> CombatState:
	var map: Dictionary = MAPS[scenario]
	var s: CombatState = empty_state(scenario, ap, knowledge_level)
	s.units.append(make_unit(CombatState.HERO_ID, &"heroine", IsoGrid.parse_cell(map["hero"])))
	var next_id: int = 1
	for entry: Array in map["enemies"]:
		s.units.append(make_unit(next_id, entry[0], IsoGrid.parse_cell(entry[1])))
		next_id += 1
	dress(s, map)
	return s


static func empty_state(scenario: StringName, ap: int, knowledge_level: int) -> CombatState:
	var s: CombatState = CombatState.new()
	s.scenario = scenario
	s.ap_max = ap if ap > 0 else regles.ap_default
	s.ap = s.ap_max
	s.spells = [&"braise", &"onde"]
	for family: StringName in FAMILIES:
		s.knowledge[family] = knowledge_level
	return s


static func dress(s: CombatState, map: Dictionary) -> void:
	for name: String in map["fire"]:
		s.terrain[IsoGrid.parse_cell(name)] = CombatState.FIRE
	for name: String in map.get("water", []):
		s.terrain[IsoGrid.parse_cell(name)] = CombatState.WATER
	for name: String in map["rocks"]:
		s.obstacles[IsoGrid.parse_cell(name)] = make_obstacle(&"rocher", true, true, false)


static func make_unit(id: int, kind: StringName, cell: Vector2i) -> UnitState:
	var sheet: Dictionary = regles.unit_sheet(kind)
	var u: UnitState = UnitState.new()
	u.id = id
	u.kind = kind
	var friendly: bool = kind == &"heroine" or kind == &"objectif"
	u.team = UnitState.TEAM_HERO if friendly else UnitState.TEAM_ENEMY
	u.family = &"" if friendly else family_of(kind)
	u.cell = cell
	u.hp_max = int(sheet["hp"])
	u.hp = u.hp_max
	u.res_phys = int(sheet["phys"])
	u.res_mag = int(sheet["mag"])
	u.mp_max = int(sheet.get("mp", 0))
	u.mp = u.mp_max
	return u


static func family_of(kind: StringName) -> StringName:
	for family: StringName in FAMILIES:
		if kind in FAMILIES[family]:
			return family
	return &""


static func make_obstacle(kind: StringName, move: bool, sight: bool, destructible: bool) -> Dictionary:
	return {"kind": kind, "blocks_move": move, "blocks_sight": sight, "destructible": destructible}
