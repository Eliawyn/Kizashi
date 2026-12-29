extends "res://tests/suite_base.gd"

const Dungeons := preload("res://scripts/core/dungeons.gd")
const RunRules := preload("res://scripts/core/run_rules.gd")


func _equip(s: CombatState, first: StringName, second: StringName) -> void:
	s.spells = [first, second]


func test_onde_repousse() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"cloche", "D6")
	check(act(s, &"onde", "D6"), "Onde touche")
	equal(s.unit(1).hp, 24, "6 dégâts")
	equal(s.unit(1).cell, at("D5"), "recul d'une case")
	s.obstacles[at("D4")] = Scenarios.make_obstacle(&"rocher", true, true, false)
	s.unit(1).cell = at("D5")
	s.used_spells.clear()
	s.ap = 3
	s.revision += 1
	check(act(s, &"onde", "D5"), "Onde bloquée")
	equal(s.unit(1).hp, 12, "6 + collision 6")
	equal(s.unit(1).cell, at("D5"), "pas de recul")


func test_rafale_decale_ou_dissipe() -> void:
	var s: CombatState = empty_state("D8")
	_equip(s, &"rafale", &"braise")
	add_enemy(s, 1, &"encensoir", "D6")
	check(reason(s, &"rafale", "D6").contains("direction"), "destination exigée")
	var dests: Array[Vector2i] = Rules.gust_destinations(s, at("D6"), s.hero().cell)
	equal(dests.size(), 2, "deux côtés")
	check(at("C6") in dests and at("E6") in dests, "gauche et droite")
	var cmd: CombatCommand = CombatCommand.make(&"rafale", at("D6"), s.revision, at("C6"))
	check(not Rules.execute(s, cmd).is_empty(), "décalage")
	equal(s.unit(1).cell, at("C6"), "Encensoir décalé")
	equal(s.unit(1).hp, 18, "aucun dégât")
	s.used_spells.clear()
	s.ap = 3
	s.revision += 1
	s.terrain[at("D5")] = CombatState.STEAM
	check(act(s, &"rafale", "D5"), "vapeur ciblée")
	check(not s.terrain.has(at("D5")), "vapeur dissipée")


func test_grappin_attire() -> void:
	var s: CombatState = empty_state("D8")
	_equip(s, &"grappin", &"braise")
	add_enemy(s, 1, &"bec", "D4")
	check(reason(s, &"grappin", "D7").contains("commence"), "trop près")
	check(act(s, &"grappin", "D4"), "Grappin")
	equal(s.unit(1).hp, 12, "9 dégâts")
	equal(s.unit(1).cell, at("D7"), "attiré jusqu'au contact")


func test_gardien_ancre() -> void:
	var order: Array[StringName] = [Dungeons.KILN, Dungeons.MARSH]
	var s: CombatState = Dungeons.build(Dungeons.THRESHOLD, 0, order, 1, 2)
	_equip(s, &"onde", &"rafale")
	s.waves.clear()
	s.units = [s.hero(), s.unit(9)] as Array[UnitState]
	s.hero().cell = at("D4")
	s.unit(9).cell = at("D2")
	check(act(s, &"onde", "D2"), "Onde sur le Gardien ouvert")
	equal(s.unit(9).hp, 42, "6 dégâts")
	equal(s.unit(9).cell, at("D2"), "il ne bouge pas")


func test_baton_premier_coup() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"cloche", "D7")
	s.bonus["staff_focus"] = 3
	check(act(s, &"baton", "D7"), "premier coup")
	equal(s.unit(1).hp, 21, "9 dégâts")
	check(act(s, &"baton", "D7"), "second coup")
	equal(s.unit(1).hp, 15, "6 dégâts ensuite")


func test_sort_non_equipe() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"bec", "D6")
	check(reason(s, &"rafale", "D6").contains("pas équipé"), "Rafale absente")
	check(reason(s, &"grappin", "D6").contains("pas équipé"), "Grappin absent")


func test_bec_recule_et_tire() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"bec", "D7")
	var action: EnemyAction = Planner.forecast(s).actions[0]
	equal(action.type, EnemyAction.SHOT, "tir de recul")
	check(action.to != at("D7"), "a reculé")
	equal(action.amount, 9, "9 dégâts")
	finish(s)
	equal(s.unit(1).cell, action.to, "Bec a suivi son recul")
	equal(s.hero().hp, 45, "PV après le tir")
	equal(Planner.forecast(s).actions[0].type, EnemyAction.SHOT, "tour suivant : tir habituel")
	equal(Planner.forecast(s).actions[0].amount, 9, "9 dégâts")


func test_garde_de_salle_relue() -> void:
	var r := RunRules.begin(3)
	RunRules.choose_order(r, Dungeons.KILN)
	r.bonuses.append({"key": "staff_focus", "stage": 0, "exit": true})
	r.bonuses.append({"key": "room_shield", "stage": 1, "exit": true})
	r.stage = 2
	r.order = [Dungeons.KILN, Dungeons.MARSH]
	check(RunRules.enter(r), "Seuil ouvert")
	equal(r.combat.hero().shield, 3, "bouclier de salle")
	equal(r.combat.hero().shield_from, -2, "source de salle")
	var copy: CombatState = CombatState.from_dict(r.combat.to_dict())
	check(copy != null, "combat relu")
	equal(copy.hero().shield_from, -2, "source conservée")
	finish(r.combat)
	equal(r.combat.hero().shield, 0, "garde expirée après le tour ennemi")
