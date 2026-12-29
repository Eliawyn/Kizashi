extends "res://tests/suite_base.gd"

const Dungeons := preload("res://scripts/core/dungeons.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const RunRules := preload("res://scripts/core/run_rules.gd")


func _win(r: RunState) -> void:
	r.combat.units = [r.combat.hero()] as Array[UnitState]
	r.combat.waves.clear()
	r.combat.phase = CombatState.VICTORY
	RunRules.finish_combat(r)


func test_ordre_et_double_appel() -> void:
	var r: RunState = RunRules.begin(4)
	check(RunRules.choose_order(r, Dungeons.MARSH), "ordre choisi")
	check(not RunRules.choose_order(r, Dungeons.KILN), "second choix refusé")
	equal(r.order, [Dungeons.MARSH, Dungeons.KILN] as Array[StringName], "l'autre donjon suit")
	check(RunRules.enter(r), "entrée")
	check(not RunRules.enter(r), "seconde entrée refusée")
	equal(r.combat.unit(1).kind, &"crabe", "salle des marais")


func test_bonus_durees_et_double_attribution() -> void:
	var r: RunState = RunRules.begin(4)
	RunRules.choose_order(r, Dungeons.KILN)
	RunRules.enter(r)
	_win(r)
	equal(r.phase, RunState.ROOM_BONUS, "bonus de salle")
	check(RunRules.choose_bonus(r, "ember_damage"), "braise prise")
	check(not RunRules.choose_bonus(r, "wave_range"), "second choix refusé")
	equal(Rules.skill_damage(r.combat, CombatCommand.EMBER), 15, "braise renforcée")
	_win(r)
	equal(r.phase, RunState.EXIT_BONUS, "bonus de sortie")
	r.hp = 10
	r.combat = null
	check(RunRules.choose_bonus(r, "hero_hp"), "PV pris")
	equal(r.hp_max(), 60, "maximum relevé")
	equal(r.hp, 16, "soin de 6")
	RunRules.enter(r)
	check(not r.combat.bonus.has("ember_damage"), "bonus de donjon oublié")
	equal(r.combat.hero().hp_max, 60, "PV de run conservés")
	equal(Rules.skill_damage(r.combat, CombatCommand.STAFF), 6, "bâton inchangé")


func test_bonus_salle_selon_les_sorts() -> void:
	var r: RunState = RunRules.begin(4)
	RunRules.choose_order(r, Dungeons.KILN)
	check(RunRules.choose_spells(r, &"menhir", &"averse"), "sorts du jalon E")
	RunRules.enter(r)
	_win(r)
	equal(r.phase, RunState.ROOM_BONUS, "bonus de salle")
	equal(RunRules.choices(r), ["menhir_damage", "rain_range"] as Array[String], "offres des sorts équipés")
	check(RunRules.choose_bonus(r, "menhir_damage"), "Menhir pris")
	equal(Rules.skill_damage(r.combat, CombatCommand.MENHIR), 18, "Menhir renforcé")


func test_defaite_mene_au_bilan() -> void:
	var r: RunState = RunRules.begin(4)
	RunRules.choose_order(r, Dungeons.KILN)
	RunRules.enter(r)
	r.combat.hero().hp = 0
	r.combat.phase = CombatState.DEFEAT
	check(RunRules.finish_combat(r), "combat clos")
	equal(r.phase, RunState.REPORT, "bilan")
	check(not r.is_won(), "défaite")
	check(not RunRules.finish_combat(r), "pas de double clôture")


func test_sauvegarde_run_et_migration() -> void:
	var folder: String = fresh_folder("run")
	var session: Session = Session.new(SaveStore.new(folder))
	session.begin_run(9)
	check(session.enter_stage(Dungeons.MARSH), "entrée")
	session.confirm(session.preview(&"pas", at("D7")))
	var other: Session = Session.new(SaveStore.new(folder))
	other.resume()
	check(other.open_run_combat(), "combat de run repris")
	equal(other.state.hero().cell, at("D7"), "case conservée")
	equal(other.run.order[0], Dungeons.MARSH, "ordre conservé")

	var v1: Dictionary = {
		"version": 1,
		"combat": Scenarios.build(Scenarios.LEARNING).to_dict(),
		"progression": {"guide": {"active": false, "braise": true, "onde": true}},
	}
	var combat: Dictionary = v1["combat"]
	combat.erase("bonus")
	combat.erase("waves")
	combat.erase("waves_total")
	for unit: Dictionary in combat["units"]:
		unit.erase("shield")
		unit.erase("shield_from")
		unit.erase("mark")
	combat["knowledge"] = {"four": 1}
	var file: FileAccess = FileAccess.open(session.store.main_path(), FileAccess.WRITE)
	file.store_string(JSON.stringify(v1))
	file.close()
	var migrated: Dictionary = session.store.read()
	check(migrated["state"] != null, "combat du jalon A relu")
	equal(migrated["run"], null, "aucune run inventée")
	equal(migrated["state"].knowledge_of(Scenarios.FAMILY_MARSH), 1, "connaissance reportée")


func test_bonus_en_double_refuse() -> void:
	var r: RunState = RunRules.begin(4)
	RunRules.choose_order(r, Dungeons.KILN)
	RunRules.enter(r)
	_win(r)
	RunRules.choose_bonus(r, "wave_range")
	var bad: Dictionary = r.to_dict()
	bad["bonuses"].append({"key": "ember_damage", "stage": 0, "exit": false})
	equal(RunState.from_dict(bad), null, "source déjà servie")
	check(RunState.from_dict(r.to_dict()) != null, "run valide relue")


func test_reprise_apres_chaque_transition() -> void:
	var folder: String = fresh_folder("transitions")
	var session: Session = Session.new(SaveStore.new(folder))
	session.begin_run(2)
	session.enter_stage(Dungeons.KILN)
	_win(session.run)
	session.run.combat = null
	session.save()
	var other: Session = Session.new(SaveStore.new(folder))
	other.resume()
	equal(other.run.phase, RunState.ROOM_BONUS, "bonus de salle repris")
	check(other.choose_bonus("wave_range"), "choix repris")
	other = Session.new(SaveStore.new(folder))
	other.resume()
	equal(other.run.phase, RunState.COMBAT, "salle 2 reprise")
	equal(other.run.room, 1, "deuxième salle")
	_win(other.run)
	other.run.combat = null
	other.save()
	other = Session.new(SaveStore.new(folder))
	other.resume()
	equal(other.run.phase, RunState.EXIT_BONUS, "bonus de sortie repris")
	check(other.choose_bonus("staff_damage"), "sortie choisie")
	other = Session.new(SaveStore.new(folder))
	other.resume()
	equal(other.run.phase, RunState.HUB, "hub repris")
	check(other.enter_stage(&""), "second donjon")
	other = Session.new(SaveStore.new(folder))
	other.resume()
	equal(other.run.phase, RunState.COMBAT, "second donjon repris")
	equal(other.run.stage, 1, "étape 2")
	# Termine le second donjon, puis reprend le Seuil en plein combat.
	for _i: int in range(2):
		_win(other.run)
		other.run.combat = null
		other.save()
		other = Session.new(SaveStore.new(folder))
		other.resume()
		if other.run.phase == RunState.ROOM_BONUS:
			other.choose_bonus("ember_damage")
		elif other.run.phase == RunState.EXIT_BONUS:
			other.choose_bonus("hero_hp")
	other = Session.new(SaveStore.new(folder))
	other.resume()
	equal(other.run.phase, RunState.HUB, "hub avant le Seuil")
	check(other.enter_stage(&""), "Seuil ouvert")
	var hp: int = other.run.combat.hero().hp
	other = Session.new(SaveStore.new(folder))
	other.resume()
	equal(other.run.phase, RunState.COMBAT, "Seuil repris")
	equal(other.run.combat.hero().hp, hp, "PV du Seuil conservés")
	_win(other.run)
	other.run.combat = null
	other.save()
	other = Session.new(SaveStore.new(folder))
	other.resume()
	equal(other.run.phase, RunState.REPORT, "bilan repris")
	check(other.run.is_won(), "bilan de victoire")
