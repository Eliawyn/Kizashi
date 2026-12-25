extends RefCounted
## Assertions communes. Chaque méthode test_* d'une suite est un test.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")
const EnemyAction := preload("res://scripts/core/enemy_action.gd")
const Rules := preload("res://scripts/core/combat_rules.gd")
const Planner := preload("res://scripts/core/enemy_planner.gd")
const Forecast := preload("res://scripts/core/forecast.gd")
const Scenarios := preload("res://scripts/core/scenarios.gd")
const Intent := preload("res://scripts/core/intent_presenter.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const SaveStore := preload("res://scripts/game/save_store.gd")
const Session := preload("res://scripts/game/combat_session.gd")
const Settings := preload("res://scripts/game/settings.gd")

const TEST_FOLDER: String = "user://tests"

var tree: SceneTree
var failures: Array[String] = []
var assertions: int = 0


func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)


func equal(actual: Variant, expected: Variant, message: String) -> void:
	assertions += 1
	if actual != expected:
		failures.append("%s : attendu %s, obtenu %s" % [message, expected, actual])


func at(name: String) -> Vector2i:
	return IsoGrid.parse_cell(name)


func act(s: CombatState, skill: StringName, cell: String) -> bool:
	return not Rules.execute(s, CombatCommand.make(skill, at(cell), s.revision)).is_empty()


func reason(s: CombatState, skill: StringName, cell: String) -> String:
	return Rules.check(s, CombatCommand.make(skill, at(cell), s.revision))["reason"]


## Joue réellement la phase ennemie, comme le fait la session.
func finish(s: CombatState) -> Array[EnemyAction]:
	var actions: Array[EnemyAction] = []
	var events: Array[Dictionary] = []
	Planner.play_enemy_phase(s, actions, events)
	return actions


func empty_state(hero_cell: String = "D8") -> CombatState:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING)
	s.units = [Scenarios.make_unit(0, &"heroine", at(hero_cell))]
	s.terrain.clear()
	s.obstacles.clear()
	return s


func add_enemy(s: CombatState, id: int, kind: StringName, cell: String) -> UnitState:
	var u: UnitState = Scenarios.make_unit(id, kind, at(cell))
	s.units.append(u)
	return u


func fresh_folder(name: String) -> String:
	var folder: String = TEST_FOLDER.path_join(name)
	var store: SaveStore = SaveStore.new(folder)
	store.clear()
	DirAccess.remove_absolute(folder.path_join(Settings.FILE_NAME))
	return folder


func fresh_session(name: String, scenario: StringName = Scenarios.LEARNING, ap: int = 0) -> Session:
	var session: Session = Session.new(SaveStore.new(fresh_folder(name)))
	session.start(scenario, ap)
	return session
