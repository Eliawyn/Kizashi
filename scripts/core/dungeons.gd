extends RefCounted
## Salles fixes des donjons et du Seuil. Une salle place des rôles ; la famille fournit les candidats.

const CombatState := preload("res://scripts/core/combat_state.gd")
const Scenarios := preload("res://scripts/core/scenarios.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const Spawn := preload("res://scripts/core/spawn_rules.gd")

const KILN: StringName = Scenarios.FAMILY_KILN
const MARSH: StringName = Scenarios.FAMILY_MARSH
const THRESHOLD: StringName = Scenarios.FAMILY_THRESHOLD
const CHOICES: Array[StringName] = [KILN, MARSH]
const GUARDIAN_ID: int = 9

const FIGHTER: StringName = &"combattant"
const SHOOTER: StringName = &"tireur"
const SUPPORT: StringName = &"soutien"

const TITLES: Dictionary = {KILN: "Four des braises", MARSH: "Marais de papier", THRESHOLD: "Seuil"}

## Un rôle à un seul candidat est fixe. Ajouter un candidat suffit à activer le tirage.
const CANDIDATES: Dictionary = {
	KILN: {FIGHTER: [&"cloche"], SHOOTER: [&"bec"], SUPPORT: [&"encensoir"]},
	MARSH: {FIGHTER: [&"crabe"], SHOOTER: [&"heron"], SUPPORT: [&"lotus"]},
}

## `spots` : placement historique de secours. `starts` : cases candidates du jalon D.
## Marais 2 : E3 est un rocher, remplacé par E2.
const ROOMS: Dictionary = {
	KILN: [
		{"hero": "D8", "fire": ["D5"], "water": [], "rocks": ["B4", "F4", "C6"],
			"spots": [[FIGHTER, "E3"], [SHOOTER, "D1"]],
			"starts": ["B2", "D1", "F2", "C3", "E3", "D4"]},
		{"hero": "D9", "fire": ["C5", "E5"], "water": [], "rocks": ["B3", "D4", "F6"],
			"spots": [[FIGHTER, "E3"], [SHOOTER, "C1"], [SUPPORT, "D2"]],
			"starts": ["B2", "C1", "D2", "F2", "C3", "E3"]},
	],
	MARSH: [
		{"hero": "D8", "fire": [], "water": ["C5", "E4"], "rocks": ["B6", "F5", "D3"],
			"spots": [[FIGHTER, "C3"], [SHOOTER, "E2"]],
			"starts": ["B2", "D1", "E2", "C3", "F3", "D4"]},
		{"hero": "D9", "fire": [], "water": ["D5", "B4"], "rocks": ["C6", "E3", "F7"],
			"spots": [[FIGHTER, "D4"], [SHOOTER, "C2"], [SUPPORT, "D2"]],
			"starts": ["B3", "C2", "D2", "F2", "E2", "D4"]},
	],
	THRESHOLD: [
		{"hero": "D8", "fire": ["C4"], "water": ["E4"], "rocks": ["B5", "F5"], "guardian": "D1",
			"spots": [[FIGHTER, "C3"], [SHOOTER, "E2"]],
			"starts": ["B2", "E2", "F2", "C3", "D3", "E3"]},
	],
}


static func room_count(place: StringName) -> int:
	return (ROOMS[place] as Array).size() if ROOMS.has(place) else 1


## Toutes les salles d'une run, dans l'ordre : (étape, salle).
static func steps(order: Array[StringName]) -> Array[Vector2i]:
	var list: Array[Vector2i] = []
	for stage: int in range(3):
		var place: StringName = THRESHOLD if stage == 2 else (order[stage] if stage < order.size() else KILN)
		for room: int in range(room_count(place)):
			list.append(Vector2i(stage, room))
	return list


## Tirage par rôle. Il ne dépend que de la graine et de l'endroit : une reprise redonne la même salle.
static func pick(candidates: Array, seed: int, spot_key: String) -> StringName:
	if candidates.size() == 1:
		return candidates[0]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%d/%s" % [seed, spot_key])
	return candidates[rng.randi_range(0, candidates.size() - 1)]


static func scenario_id(place: StringName, room: int) -> StringName:
	return StringName("%s_%d" % [place, room + 1])


static func build(place: StringName, room: int, order: Array[StringName], seed: int, knowledge_level: int = 2,
		visit: int = 0, spells: Array[StringName] = []) -> CombatState:
	var map: Dictionary = ROOMS[place][room]
	var s: CombatState = Scenarios.empty_state(scenario_id(place, room), 0, knowledge_level)
	s.visit = visit
	s.place_seed = seed
	if spells.size() >= 2:
		s.spells = spells.duplicate()
	s.units.append(Scenarios.make_unit(CombatState.HERO_ID, &"heroine", IsoGrid.parse_cell(map["hero"])))
	Scenarios.dress(s, map)
	if place != THRESHOLD:
		var team: Array[Dictionary] = _team(map["spots"], place, seed, String(s.scenario), 1)
		team = Spawn.assign_room(s, place, room, seed, visit, 0, team, map["spots"])
		for entry: Dictionary in team:
			s.units.append(Scenarios.make_unit(entry["id"], entry["kind"], entry["cell"]))
		return s
	for i: int in range(order.size()):
		var wave_units: Array[Dictionary] = _team(map["spots"], order[i], seed, "%s/%d" % [s.scenario, i], 1 + i * 2)
		s.waves.append({"family": order[i], "units": wave_units})
	s.waves_total = s.waves.size()
	s.units.append(Scenarios.make_unit(GUARDIAN_ID, CombatState.GUARDIAN, IsoGrid.parse_cell(map["guardian"])))
	var first: Array[Dictionary] = s.waves[0]["units"]
	first = Spawn.assign_room(s, place, room, seed, visit, 1, first, map["spots"])
	s.waves.pop_front()
	for entry: Dictionary in first:
		s.units.append(Scenarios.make_unit(entry["id"], entry["kind"], entry["cell"]))
	s.pending_cells = Spawn._cells(map.get("starts", []))
	return s


static func _team(spots: Array, family: StringName, seed: int, spot_key: String, first_id: int) -> Array[Dictionary]:
	var team: Array[Dictionary] = []
	for i: int in range(spots.size()):
		var kind: StringName = pick(CANDIDATES[family][spots[i][0]], seed, "%s/%d" % [spot_key, i])
		team.append({"id": first_id + i, "kind": kind, "cell": IsoGrid.parse_cell(spots[i][1])})
	return team
