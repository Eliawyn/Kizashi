extends RefCounted
## Seules écritures autorisées de la progression. Un second appel identique ne donne rien de plus.

const MetaState := preload("res://scripts/core/meta_state.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const Scenarios := preload("res://scripts/core/scenarios.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")


## Niveau lu par une salle de run. La comparaison et une run migrée du jalon B forcent le niveau 2.
static func knowledge_for(meta: MetaState, family: StringName, run: RunState) -> int:
	if run != null and run.legacy_full:
		return 2
	if meta.full_intents:
		return 2
	if meta.family_wins(family) >= regles.knowledge_victories:
		return 2
	if meta.family_met(family) >= regles.knowledge_encounters:
		return 1
	return 0


static func apply_knowledge(meta: MetaState, combat: CombatState, run: RunState) -> void:
	for family: StringName in Scenarios.FAMILIES:
		combat.knowledge[family] = knowledge_for(meta, family, run)


## Familles présentes, y compris les unités déjà tombées. Une vague pas encore arrivée ne compte pas.
static func families_in(combat: CombatState) -> Array[StringName]:
	var found: Array[StringName] = []
	if combat == null:
		return found
	for unit: UnitState in combat.units:
		if unit.team != UnitState.TEAM_ENEMY or unit.family == &"":
			continue
		if not unit.family in found:
			found.append(unit.family)
	return found


## Note les rencontres. Renvoie les succès nouvellement acquis.
static func note_encounters(meta: MetaState, combat: CombatState) -> Array[String]:
	var gained: Array[String] = []
	for family: StringName in families_in(combat):
		var entry: Dictionary = meta.families[family]
		if int(entry["met"]) == 0:
			entry["met"] = 1
			var id: String = MetaState.achievement_id(family, "rencontre")
			if not id in meta.achievements:
				meta.achievements.append(id)
				gained.append(id)
	return gained


## Une victoire de combat compte pour chaque famille qui y était présente.
## Les morts sont retirées de l'état : la liste des familles vues pendant le combat fait foi.
static func note_victory(meta: MetaState, families: Array[StringName]) -> Array[String]:
	var gained: Array[String] = []
	for family: StringName in families:
		if not meta.families.has(family):
			continue
		var entry: Dictionary = meta.families[family]
		if int(entry["met"]) == 0:
			entry["met"] = 1
			var met_id: String = MetaState.achievement_id(family, "rencontre")
			if not met_id in meta.achievements:
				meta.achievements.append(met_id)
				gained.append(met_id)
		entry["wins"] = int(entry["wins"]) + 1
		if int(entry["wins"]) >= regles.knowledge_victories:
			var id: String = MetaState.achievement_id(family, "trois")
			if not id in meta.achievements:
				meta.achievements.append(id)
				gained.append(id)
	return gained


static func node_cost(_id: String) -> int:
	return regles.node_cost


static func can_unlock(meta: MetaState, id: String) -> bool:
	return id in MetaState.NODES and not meta.has_node(id) and meta.points >= node_cost(id)


static func unlock(meta: MetaState, id: String) -> bool:
	if not can_unlock(meta, id):
		return false
	meta.points -= node_cost(id)
	meta.nodes.append(id)
	return true


static func tree_hp(meta: MetaState) -> int:
	return regles.node_hero_hp if meta.has_node(MetaState.NODE_COMMON) else 0


static func tree_wave(meta: MetaState) -> int:
	return regles.node_wave_range if meta.has_node(MetaState.NODE_PERSONAL) else 0


## Donjons dont le bonus de sortie a déjà été pris. Le Seuil n'en fait pas partie.
static func dungeons_finished(run: RunState) -> int:
	var done: int = 0
	for stage: int in range(2):
		if run.has_bonus(stage, true):
			done += 1
	return done


## Crédite les points une seule fois, au bilan. Renvoie le nombre ajouté.
static func credit(meta: MetaState, run: RunState) -> int:
	if run == null or run.phase != RunState.REPORT or run.credited:
		return 0
	var gained: int = dungeons_finished(run) * regles.point_per_dungeon
	meta.points += gained
	run.credited = true
	run.points_gained = gained
	return gained


static func add_measure(meta: MetaState, run: RunState, key: String, amount: int) -> void:
	if amount == 0 or not key in MetaState.MEASURES:
		return
	meta.measures[key] = int(meta.measures.get(key, 0)) + amount
	if run != null:
		run.measures[key] = int(run.measures.get(key, 0)) + amount


static func achievement_label(id: String) -> String:
	var parts: PackedStringArray = id.split("_")
	if parts.size() != 2:
		return id
	var family: String = {"four": "Four", "marais": "Marais", "seuil": "Seuil"}.get(parts[0], parts[0])
	if parts[1] == "rencontre":
		return "%s · première rencontre" % family
	if parts[1] == "trois":
		return "%s · trois victoires" % family
	return id
