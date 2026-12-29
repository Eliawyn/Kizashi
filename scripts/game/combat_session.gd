extends RefCounted
## Partie en cours : seule détentrice de l'état réel. Toute transition est sauvegardée avant
## que la présentation n'en reçoive les événements. La run et l'entraînement ne se mélangent jamais.

const CombatState := preload("res://scripts/core/combat_state.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")
const Rules := preload("res://scripts/core/combat_rules.gd")
const Planner := preload("res://scripts/core/enemy_planner.gd")
const Forecast := preload("res://scripts/core/forecast.gd")
const Scenarios := preload("res://scripts/core/scenarios.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const RunRules := preload("res://scripts/core/run_rules.gd")
const MetaState := preload("res://scripts/core/meta_state.gd")
const MetaRules := preload("res://scripts/core/meta_rules.gd")
const SaveStore := preload("res://scripts/game/save_store.gd")
const Preview := preload("res://scripts/game/preview.gd")
const EnemyAction := preload("res://scripts/core/enemy_action.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")

## Combat affiché : celui de la run si `in_run`, sinon l'entraînement. Reste lisible une fois fini.
var state: CombatState
var training: CombatState
var run: RunState
var meta: MetaState
var in_run: bool = false
var store: SaveStore
## Guide du tutoriel : {active, braise, onde}. Les deux derniers notent les aperçus déjà vus.
var guide: Dictionary = {"active": true, "braise": false, "onde": false}
## Succès acquis depuis le dernier bilan affiché, pour l'écran de fin.
var fresh_achievements: Array[String] = []
## Le menu de test a fixé la connaissance du combat en cours. La salle suivante reprend les seuils.
var test_override: bool = false

var _forecast: Forecast
var _forecast_revision: int = -1


func _init(p_store: SaveStore) -> void:
	store = p_store
	meta = MetaState.empty()


## Relit la dernière sauvegarde valide et renvoie son statut. L'entraînement devient le combat affiché.
func resume() -> StringName:
	var content: Dictionary = store.read()
	training = content["state"]
	run = content["run"]
	meta = content["meta"] if content.get("meta") is MetaState else MetaState.empty()
	for key: String in guide:
		if (content["guide"] as Dictionary).get(key) is bool:
			guide[key] = content["guide"][key]
	if training != null:
		open_training()
	return content["status"]


func start(scenario: StringName, ap: int = 0, knowledge_level: int = 2) -> void:
	var Dungeons = load("res://scripts/core/dungeons.gd")
	var key: String = String(scenario)
	if key.begins_with("four_") or key.begins_with("marais_") or key.begins_with("seuil_"):
		var place: StringName = StringName(key.get_slice("_", 0))
		var room: int = maxi(0, int(key.get_slice("_", 1)) - 1)
		var seed: int = training.place_seed if training != null and training.scenario == scenario else 11
		training = Dungeons.build(place, room, [Dungeons.KILN, Dungeons.MARSH], seed, knowledge_level)
		if ap > 0:
			training.ap = ap
			training.ap_max = ap
	else:
		training = Scenarios.build(scenario, ap, knowledge_level)
	open_training()
	save()


func replay_spawn() -> void:
	if training == null:
		return
	start(training.scenario, training.ap_max, training.knowledge_of(Scenarios.FAMILY_KILN))


func reroll_spawn() -> void:
	if training == null:
		return
	training.place_seed += 1
	training.visit += 1
	var Dungeons = load("res://scripts/core/dungeons.gd")
	var key: String = String(training.scenario)
	if key.begins_with("four_") or key.begins_with("marais_") or key.begins_with("seuil_"):
		var place: StringName = StringName(key.get_slice("_", 0))
		var room: int = maxi(0, int(key.get_slice("_", 1)) - 1)
		var ap: int = training.ap_max
		var level: int = training.knowledge_of(Scenarios.FAMILY_KILN)
		training = Dungeons.build(place, room, [Dungeons.KILN, Dungeons.MARSH], training.place_seed, level, training.visit)
		training.ap = ap
		training.ap_max = ap
		open_training()
		save()


func force_historical() -> void:
	if training == null:
		return
	var Dungeons = load("res://scripts/core/dungeons.gd")
	var IsoGrid = load("res://scripts/core/iso_grid.gd")
	var key: String = String(training.scenario)
	if not (key.begins_with("four_") or key.begins_with("marais_") or key.begins_with("seuil_")):
		return
	var place: StringName = StringName(key.get_slice("_", 0))
	var room: int = maxi(0, int(key.get_slice("_", 1)) - 1)
	var map: Dictionary = Dungeons.ROOMS[place][room]
	var spots: Array = map.get("spots", [])
	var i: int = 0
	for u in training.enemies():
		if u.kind == CombatState.GUARDIAN:
			continue
		if i < spots.size():
			u.cell = IsoGrid.parse_cell(str(spots[i][1]))
			training.spawn_assign[str(u.id)] = u.cell
		i += 1
	open_training()
	save()


func restart() -> void:
	start(training.scenario, training.ap_max, training.knowledge_of(Scenarios.FAMILY_KILN))


func open_training() -> void:
	in_run = false
	test_override = false
	_adopt(training)


func save() -> bool:
	return store.write(training, guide, run, meta)


## Même niveau pour toutes les familles : c'est un réglage de test, pas une progression.
func set_knowledge(level: int) -> void:
	var value: int = clampi(level, 0, 2)
	if in_run:
		run.knowledge_level = value
		test_override = true
	for family: StringName in Scenarios.FAMILIES:
		state.knowledge[family] = value
	save()


# --- Run -----------------------------------------------------------------------------------------

func begin_run(seed: int) -> void:
	var Talents = load("res://scripts/core/talents.gd")
	var spells: Array[StringName] = [&"braise", &"onde"]
	run = RunRules.begin(seed, MetaRules.tree_hp(meta), MetaRules.tree_wave(meta),
		Talents.combat_bonus(meta, spells))
	run.weapon = Talents.selected_weapon(meta)
	in_run = false
	test_override = false
	fresh_achievements.clear()
	save()


func run_in_progress() -> bool:
	return run != null and run.phase != RunState.REPORT


## Reprend le combat de la run là où il en était. Faux si la run n'est pas en combat.
func open_run_combat() -> bool:
	if run == null or run.phase != RunState.COMBAT:
		return false
	in_run = true
	test_override = false
	_adopt(run.combat)
	_note_room()
	save()
	return true


## Fixe l'ordre si c'est encore possible, puis entre dans l'étape en cours.
func enter_stage(first: StringName) -> bool:
	if run == null or run.phase != RunState.HUB:
		return false
	if run.order.is_empty() and first != &"" and not RunRules.choose_order(run, first):
		return false
	if run.order.is_empty():
		return false
	RunRules.enter(run)
	run.fight_families.clear()
	open_run_combat()
	save()
	return true


func choose_bonus(key: String) -> bool:
	if run == null or not RunRules.choose_bonus(run, key):
		return false
	if run.phase == RunState.COMBAT:
		run.fight_families.clear()
		open_run_combat()
	else:
		in_run = false
	save()
	return true


func set_full_intents(on: bool) -> void:
	meta.full_intents = on
	save()


func unlock_node(id: String) -> bool:
	if not MetaRules.unlock(meta, id):
		return false
	save()
	return true


func refund_node(id: String) -> bool:
	var Talents = load("res://scripts/core/talents.gd")
	if not Talents.refund(meta, id):
		return false
	save()
	return true


func reset_talents() -> void:
	var Talents = load("res://scripts/core/talents.gd")
	Talents.reset_all(meta)
	save()


func adjust_points(delta: int) -> void:
	var Talents = load("res://scripts/core/talents.gd")
	Talents.adjust_points(meta, delta)
	save()


## Crédite le bilan une seule fois. Sans effet si le bilan a déjà été réglé.
func settle_report() -> int:
	if run == null:
		return 0
	var gained: int = MetaRules.credit(meta, run)
	if gained > 0 or run.credited:
		save()
	return gained


## Rattache le combat qui vient de changer à son propriétaire et clôt une salle terminée.
func _commit() -> void:
	if in_run:
		run.combat = state
		if not test_override:
			_note_room()
		else:
			_record_encounters()
		if state.is_over():
			_close_fight()
	else:
		training = state
	save()


func _close_fight() -> void:
	var won: bool = state.phase == CombatState.VICTORY
	_record_encounters()
	if won:
		_remember(MetaRules.note_victory(meta, run.fight_families))
	MetaRules.add_measure(meta, run, "turns", state.turn)
	RunRules.finish_combat(run)
	if run.phase == RunState.REPORT:
		MetaRules.credit(meta, run)


func _note_room() -> void:
	if run == null or run.combat == null:
		return
	_record_encounters()
	if not test_override:
		MetaRules.apply_knowledge(meta, run.combat, run)
		if state == run.combat:
			state.knowledge = run.combat.knowledge


func _record_encounters() -> void:
	if run == null or run.combat == null:
		return
	for family: StringName in MetaRules.families_in(run.combat):
		if not family in run.fight_families:
			run.fight_families.append(family)
	_remember(MetaRules.note_encounters(meta, run.combat))


func _remember(gained: Array[String]) -> void:
	for id: String in gained:
		if not id in fresh_achievements:
			fresh_achievements.append(id)


# --- Combat --------------------------------------------------------------------------------------


## Prévision du tour ennemi si le joueur s'arrêtait maintenant.
func forecast() -> Forecast:
	if _forecast == null or _forecast_revision != state.revision:
		_forecast = Planner.forecast(state)
		_forecast_revision = state.revision
	return _forecast


func preview(skill: StringName, cell: Vector2i, dest: Vector2i = IsoGrid.INVALID) -> Preview:
	var p: Preview = Preview.new()
	p.command = CombatCommand.make(skill, cell, state.revision, dest)
	p.before = forecast()
	var verdict: Dictionary = Rules.check(state, p.command)
	p.ok = verdict["ok"]
	p.reason = verdict["reason"]
	p.cost = verdict["cost"]
	p.path = verdict["path"]
	if p.ok:
		p.state_after = state.clone()
		p.events = Rules.execute(p.state_after, p.command)
		p.after = Planner.forecast(p.state_after)
	return p


## Applique un aperçu après revalidation. Renvoie les événements, ou rien s'il est périmé.
func confirm(p: Preview) -> Array[Dictionary]:
	var before_hp: int = state.hero().hp
	var before: Forecast = forecast()
	var events: Array[Dictionary] = Rules.execute(state, p.command)
	if not events.is_empty():
		if p.command.skill in CombatCommand.SPELLS:
			finish_guide()
		_measure_action(p.command.skill, before, before_hp)
		_commit()
	return events


## Résout tout le tour ennemi sur une copie, l'adopte et le sauvegarde d'un bloc.
func end_turn() -> Array[Dictionary]:
	if state.is_over():
		return []
	var before_hp: int = state.hero().hp
	var result: Forecast = Planner.forecast(state)
	_adopt(result.state)
	finish_guide()
	_measure_damage(before_hp)
	_commit()
	return result.events


func _measure_action(skill: StringName, before: Forecast, before_hp: int) -> void:
	if not in_run or run == null:
		return
	if skill == CombatCommand.EMBER:
		MetaRules.add_measure(meta, run, "braise", 1)
	elif skill == CombatCommand.WAVE:
		MetaRules.add_measure(meta, run, "onde", 1)
	MetaRules.add_measure(meta, run, "intents", _intent_changes(before, forecast()))
	_measure_damage(before_hp)


func _measure_damage(before_hp: int) -> void:
	if not in_run or run == null or state == null:
		return
	var lost: int = before_hp - state.hero().hp
	if lost > 0:
		MetaRules.add_measure(meta, run, "damage", lost)


## Nombre d'intentions dont le type, la cible ou l'arrivée a changé.
func _intent_changes(before: Forecast, after: Forecast) -> int:
	var changed: int = 0
	for action: EnemyAction in before.actions:
		var next: EnemyAction = after.action_of(action.unit_id)
		if next == null:
			changed += 1
			continue
		if next.type != action.type or next.target_cell != action.target_cell or next.to != action.to:
			changed += 1
	return changed


# --- Guide ---------------------------------------------------------------------------------------

func guide_running() -> bool:
	return bool(guide["active"]) and not in_run and state.scenario == Scenarios.LEARNING and not state.is_over()


func move_locked() -> bool:
	return guide_running() and not (guide["braise"] and guide["onde"])


## Note qu'un sort a été prévisualisé. Renvoie vrai si cela vient de débloquer le déplacement.
func note_preview(skill: StringName) -> bool:
	if not guide_running() or not skill in CombatCommand.SPELLS or guide[String(skill)]:
		return false
	guide[String(skill)] = true
	save()
	return not move_locked()


func finish_guide() -> void:
	guide["active"] = false


func reset_guide() -> void:
	guide = {"active": true, "braise": false, "onde": false}


func _adopt(p_state: CombatState) -> void:
	state = p_state
	_forecast = null
