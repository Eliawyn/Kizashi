extends "res://tests/suite_base.gd"

const Dungeons := preload("res://scripts/core/dungeons.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const RunRules := preload("res://scripts/core/run_rules.gd")
const MetaState := preload("res://scripts/core/meta_state.gd")
const MetaRules := preload("res://scripts/core/meta_rules.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")


func _win_room(session: Session) -> void:
	# Comme en jeu : une unité à 0 PV quitte l'état avant la clôture.
	var kept: Array[UnitState] = [session.run.combat.hero()]
	session.run.combat.units = kept
	session.run.combat.waves.clear()
	session.run.combat.phase = CombatState.VICTORY
	session.state = session.run.combat
	session.in_run = true
	session._commit()


func _lose_room(session: Session) -> void:
	session.run.combat.hero().hp = 0
	session.run.combat.phase = CombatState.DEFEAT
	session.state = session.run.combat
	session.in_run = true
	session._commit()


func _finish_dungeon(session: Session, room_bonus: String, exit_bonus: String) -> void:
	_win_room(session)
	check(session.choose_bonus(room_bonus), "bonus de salle")
	_win_room(session)
	check(session.choose_bonus(exit_bonus), "bonus de sortie")


func test_seuils_dans_les_donnees() -> void:
	equal(regles.knowledge_encounters, 1, "première rencontre")
	equal(regles.knowledge_victories, 3, "trois victoires")
	var meta: MetaState = MetaState.empty()
	equal(MetaRules.knowledge_for(meta, Scenarios.FAMILY_KILN, null), 0, "jamais vue")
	meta.families[Scenarios.FAMILY_KILN] = {"met": 1, "wins": 0}
	equal(MetaRules.knowledge_for(meta, Scenarios.FAMILY_KILN, null), 1, "rencontrée")
	meta.families[Scenarios.FAMILY_KILN] = {"met": 1, "wins": 2}
	equal(MetaRules.knowledge_for(meta, Scenarios.FAMILY_KILN, null), 1, "deux victoires")
	meta.families[Scenarios.FAMILY_KILN] = {"met": 1, "wins": 3}
	equal(MetaRules.knowledge_for(meta, Scenarios.FAMILY_KILN, null), 2, "trois victoires")
	meta.full_intents = true
	meta.families[Scenarios.FAMILY_KILN] = {"met": 0, "wins": 0}
	equal(MetaRules.knowledge_for(meta, Scenarios.FAMILY_KILN, null), 2, "comparaison")


func test_rencontre_puis_niveau_en_run() -> void:
	var session: Session = Session.new(SaveStore.new(fresh_folder("rencontre")))
	session.begin_run(3)
	session.enter_stage(Dungeons.KILN)
	equal(session.meta.family_met(Scenarios.FAMILY_KILN), 1, "four rencontré")
	equal(session.state.knowledge_of(Scenarios.FAMILY_KILN), 1, "type d'action dès la rencontre")
	equal(session.state.knowledge_of(Scenarios.FAMILY_MARSH), 0, "marais encore inconnu")
	check("four_rencontre" in session.meta.achievements, "succès de rencontre")
	_lose_room(session)
	equal(session.run.phase, RunState.REPORT, "bilan")
	equal(session.meta.points, 0, "aucun point avant le premier donjon")
	equal(session.meta.family_met(Scenarios.FAMILY_KILN), 1, "la rencontre persiste")
	check("four_rencontre" in session.meta.achievements, "le succès persiste")


func test_trois_victoires() -> void:
	var session: Session = Session.new(SaveStore.new(fresh_folder("trois")))
	for i: int in range(3):
		session.begin_run(10 + i)
		session.enter_stage(Dungeons.KILN)
		_win_room(session)
		if i < 2:
			check(session.choose_bonus("ember_damage"), "salle suivante")
			_lose_room(session)
	equal(session.meta.family_wins(Scenarios.FAMILY_KILN), 3, "trois victoires")
	check("four_trois" in session.meta.achievements, "succès des trois victoires")
	session.begin_run(20)
	session.enter_stage(Dungeons.KILN)
	equal(session.state.knowledge_of(Scenarios.FAMILY_KILN), 2, "intention complète")


func test_credit_unique_au_bilan() -> void:
	var session: Session = Session.new(SaveStore.new(fresh_folder("credit")))
	session.begin_run(4)
	session.enter_stage(Dungeons.KILN)
	_finish_dungeon(session, "ember_damage", "staff_damage")
	equal(session.run.phase, RunState.HUB, "donjon terminé")
	equal(session.meta.points, 0, "pas encore de bilan")
	check(session.enter_stage(&""), "second donjon")
	_lose_room(session)
	equal(session.run.phase, RunState.REPORT, "bilan")
	equal(session.meta.points, 1, "un point pour un donjon")
	equal(session.run.points_gained, 1, "point annoncé")
	equal(session.settle_report(), 0, "second crédit refusé")
	equal(session.meta.points, 1, "toujours un point")
	var other: Session = Session.new(SaveStore.new(session.store.folder))
	other.resume()
	equal(other.meta.points, 1, "reprise sans second crédit")
	equal(other.settle_report(), 0, "bilan rouvert")
	equal(other.meta.points, 1, "point unique après relance")


func test_noeud_et_persistance() -> void:
	var folder: String = fresh_folder("noeud")
	var session: Session = Session.new(SaveStore.new(folder))
	session.meta.points = 1
	session.save()
	check(session.unlock_node(MetaState.NODE_COMMON), "souffle débloqué")
	check(not session.unlock_node(MetaState.NODE_COMMON), "pas deux fois")
	equal(session.meta.points, 0, "point dépensé")
	var other: Session = Session.new(SaveStore.new(folder))
	other.resume()
	check(other.meta.has_node(MetaState.NODE_COMMON), "nœud relu")
	equal(other.meta.points, 0, "points relus")
	other.begin_run(5)
	equal(other.run.hp_max(), 20, "PV du nœud")
	equal(other.run.hp, 20, "PV de départ")
	other.meta.points = 1
	check(other.unlock_node(MetaState.NODE_PERSONAL), "onde débloquée")
	equal(other.run.tree_wave, 0, "la run en cours ne change pas")
	other.begin_run(6)
	equal(other.run.tree_wave, 1, "portée pour la run suivante")
	other.enter_stage(Dungeons.MARSH)
	equal(Rules.skill_range(other.state, CombatCommand.WAVE), 4, "Onde allongée")


func test_mode_test_sans_prerequis() -> void:
	var session: Session = Session.new(SaveStore.new(fresh_folder("testmode")))
	session.start(Scenarios.LEARNING)
	equal(session.state.knowledge_of(Scenarios.FAMILY_KILN), 2, "entraînement au niveau 2")
	session.set_knowledge(0)
	equal(session.state.knowledge_of(Scenarios.FAMILY_KILN), 0, "menu sans prérequis")
	equal(session.meta.family_met(Scenarios.FAMILY_KILN), 0, "le test n'écrit pas de succès")
	session.begin_run(8)
	session.enter_stage(Dungeons.KILN)
	equal(session.state.knowledge_of(Scenarios.FAMILY_KILN), 1, "run aux seuils")
	session.set_knowledge(2)
	equal(session.state.knowledge_of(Scenarios.FAMILY_KILN), 2, "menu pendant la run")
	equal(session.meta.family_wins(Scenarios.FAMILY_KILN), 0, "succès inchangés")
	session.set_full_intents(true)
	check(session.meta.full_intents, "comparaison mémorisée")


func test_comparaison_intentions_visibles() -> void:
	var session: Session = Session.new(SaveStore.new(fresh_folder("visible")))
	session.set_full_intents(true)
	session.begin_run(2)
	session.enter_stage(Dungeons.MARSH)
	equal(session.state.knowledge_of(Scenarios.FAMILY_MARSH), 2, "intentions visibles")
	equal(session.meta.family_wins(Scenarios.FAMILY_MARSH), 0, "sans victoire")


func test_mesures_locales() -> void:
	var session: Session = Session.new(SaveStore.new(fresh_folder("mesures")))
	session.begin_run(1)
	session.enter_stage(Dungeons.KILN)
	var preview: Session.Preview = session.preview(&"pas", at("D7"))
	equal(int(session.run.measures["intents"]), 0, "l'aperçu ne mesure pas")
	check(preview.ok, "pas possible")
	session.confirm(session.preview(&"onde", at("D5")))
	check(int(session.run.measures["onde"]) >= 1, "choix d'Onde")
	session.end_turn()
	check(int(session.run.measures["damage"]) >= 0, "dégâts comptés")
	var other: Session = Session.new(SaveStore.new(session.store.folder))
	other.resume()
	equal(other.meta.measures["onde"], session.meta.measures["onde"], "mesures relues")


func test_migration_jalon_b() -> void:
	var folder: String = fresh_folder("migrateb")
	var session: Session = Session.new(SaveStore.new(folder))
	session.begin_run(9)
	session.enter_stage(Dungeons.MARSH)
	var body: Dictionary = {
		"version": 2,
		"combat": null,
		"run": session.run.to_dict(),
		"progression": {"guide": {"active": false, "braise": true, "onde": true}},
	}
	for key: String in ["tree_hp", "tree_wave", "credited", "points_gained", "legacy_full", "measures"]:
		body["run"].erase(key)
	var file: FileAccess = FileAccess.open(session.store.main_path(), FileAccess.WRITE)
	file.store_string(JSON.stringify(body))
	file.close()
	var migrated: Dictionary = session.store.read()
	check(migrated["run"] != null, "run du jalon B relue")
	check(migrated["run"].legacy_full, "intentions conservées pour cette run")
	equal(migrated["meta"].points, 0, "progression neuve")
	equal(migrated["run"].tree_hp, 0, "aucun nœud inventé")
	var other: Session = Session.new(SaveStore.new(folder))
	other.resume()
	check(other.open_run_combat(), "combat repris")
	equal(other.state.knowledge_of(Scenarios.FAMILY_MARSH), 2, "niveau 2 de la run migrée")


func test_apercu_ne_touche_pas_la_progression() -> void:
	var session: Session = Session.new(SaveStore.new(fresh_folder("apercu-meta")))
	session.begin_run(1)
	session.enter_stage(Dungeons.KILN)
	var before: String = JSON.stringify(session.meta.to_dict())
	session.preview(&"pas", at("D7"))
	equal(JSON.stringify(session.meta.to_dict()), before, "aperçu sans écriture")
