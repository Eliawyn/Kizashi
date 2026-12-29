extends "res://tests/suite_base.gd"


func test_fin_de_tour_sans_action() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING)
	finish(s)
	equal(s.hero().hp, 45, "PV héroïne")
	equal(s.turn, 2, "tour")
	equal(s.ap, 3, "PA rendus")


func test_braise_puis_fin() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING)
	act(s, &"braise", "D2")
	equal(s.unit(1).hp, 9, "PV du Bec")
	finish(s)
	equal(s.hero().hp, 45, "PV héroïne")


func test_onde_remplace_tir_par_pas() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING)
	equal(Planner.forecast(s).actions[0].type, EnemyAction.SHOT, "intention initiale")
	act(s, &"onde", "D5")
	var next: EnemyAction = Planner.forecast(s).actions[0]
	equal(next.type, EnemyAction.SPARK, "nouvelle intention")
	equal(next.to, at("D3"), "vers D3")
	finish(s)
	equal(s.hero().hp, 51, "étincelle de repli")
	equal(s.unit(1).cell, at("D3"), "Bec en D3")
	equal(s.terrain, {}, "aucune vapeur au tour suivant")


func test_reports_absents_entre_tours() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING)
	act(s, &"onde", "D5")
	finish(s)
	equal(s.ap, 3, "pas de PA reportés")
	equal(s.used_spells.size(), 0, "sorts de nouveau disponibles")


func test_bec_portee_et_diagonale() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"bec", "D1")
	equal(Planner.forecast(s).actions[0].type, EnemyAction.SHOT, "distance 7 : avance puis tire")
	s.unit(1).cell = at("E7")
	equal(Planner.forecast(s).actions[0].type, EnemyAction.SHOT, "décale puis tire")
	s.unit(1).cell = at("D7")
	equal(Planner.forecast(s).actions[0].type, EnemyAction.SHOT, "tir au contact ou après recul")


func test_egalites_nord_est_sud_ouest() -> void:
	var s: CombatState = empty_state("D5")
	add_enemy(s, 1, &"encensoir", "B7")
	check(Planner.forecast(s).actions[0].path.size() <= 2, "au plus 2 PM")
	s.unit(1).cell = at("B3")
	check(Planner.forecast(s).actions[0].path.size() <= 2, "au plus 2 PM depuis B3")
	s.unit(1).cell = at("F3")
	check(Planner.forecast(s).actions[0].path.size() <= 2, "au plus 2 PM depuis F3")


func test_cloche_charge() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"cloche", "D5")
	s.terrain[at("D6")] = CombatState.STEAM
	var a: EnemyAction = finish(s)[0]
	equal(a.type, EnemyAction.CHARGE, "charge malgré la vapeur")
	equal(s.unit(1).cell, at("D7"), "case précédant la cible")
	equal(s.hero().hp, 45, "9 dégâts")


func test_cloche_bloquee() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"cloche", "D5")
	s.obstacles[at("D6")] = Scenarios.make_obstacle(&"rocher", true, true, false)
	equal(Planner.forecast(s).actions[0].type, EnemyAction.STEP, "rocher")
	s.obstacles.clear()
	add_enemy(s, 2, &"encensoir", "D6")
	equal(Planner.forecast(s).actions[0].type, EnemyAction.STEP, "unité intermédiaire")
	s.units.pop_back()
	s.unit(1).cell = at("D4")
	equal(Planner.forecast(s).actions[0].type, EnemyAction.CHARGE, "marche 1 puis charge")


func test_soin_plafonne_et_priorites() -> void:
	var s: CombatState = empty_state("G9")
	add_enemy(s, 1, &"bec", "D1").hp = 5
	add_enemy(s, 2, &"cloche", "C3").hp = 5
	add_enemy(s, 3, &"encensoir", "D3")
	var heal: EnemyAction = Planner.forecast(s).action_of(3)
	equal(heal.target_id, 2, "plus grand nombre de PV manquants")
	# Les deux autres agissent avant l'Encensoir ; on teste sa décision seule.
	s.unit(1).hp = 15
	s.unit(2).hp = 24
	equal(Planner.decide(s, s.unit(3)).target_id, 1, "égalité : identifiant")
	equal(Planner.decide(s, s.unit(3)).amount, 6, "soin annoncé")
	s.units.remove_at(2)
	s.obstacles[at("C1")] = Scenarios.make_obstacle(&"rocher", true, true, false)
	s.obstacles[at("E1")] = Scenarios.make_obstacle(&"rocher", true, true, false)
	s.unit(1).cell = at("D1")
	s.unit(3).cell = at("D2")
	finish(s)
	equal(s.unit(1).hp, 21, "jamais au-dessus du maximum")


func test_soin_coupe_par_la_vapeur() -> void:
	var s: CombatState = empty_state("G9")
	add_enemy(s, 1, &"cloche", "D1").hp = 2
	add_enemy(s, 2, &"encensoir", "D3")
	equal(Planner.decide(s, s.unit(2)).type, EnemyAction.HEAL, "ligne libre")
	s.terrain[at("D2")] = CombatState.STEAM
	var opened: EnemyAction = Planner.decide(s, s.unit(2))
	equal(opened.type, EnemyAction.HEAL, "un pas ouvre le soin")
	equal(opened.to, at("D2"), "il entre dans la vapeur")
	equal(opened.amount, 6, "soin ouvert")


func test_encensoir_seul_est_vaincu() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"encensoir", "D2")
	var turns: int = 0
	while not s.is_over() and turns < 20:
		turns += 1
		var target: UnitState = s.unit(1)
		if target != null and s.ap >= 2:
			act(s, &"braise", IsoGrid.cell_name(target.cell))
		target = s.unit(1)
		if target != null and IsoGrid.manhattan(s.hero().cell, target.cell) == 1:
			act(s, &"baton", IsoGrid.cell_name(target.cell))
		elif target != null:
			var goals: Array[Vector2i] = [target.cell]
			var path: Array[Vector2i] = Rules.path_to(s, s.hero().cell, goals)
			if path.size() >= 2:
				act(s, &"pas", IsoGrid.cell_name(path[0]))
		if not s.is_over():
			finish(s)
	equal(s.phase, CombatState.VICTORY, "combat terminé contre lui seul")


func test_encensoir_frappe_au_contact() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"encensoir", "D7")
	finish(s)
	equal(s.hero().hp, 48, "6 dégâts")


func test_mort_avant_activation() -> void:
	var s: CombatState = Scenarios.build(Scenarios.REINFORCED, 9)
	s.unit(1).hp = 4
	act(s, &"braise", "D2")
	var f: Forecast = Planner.forecast(s)
	equal(f.action_of(1), null, "aucune intention pour un mort")
	equal(s.unit_at(at("D2")), null, "case libérée")
	var actions: Array[EnemyAction] = finish(s)
	equal(actions.size(), 2, "les deux autres agissent")
	equal(s.hero().hp, 54, "pas de tir posthume")


func test_deux_ennemis_meme_case() -> void:
	var s: CombatState = empty_state("D8")
	for name: String in ["C8", "E8", "D9"]:
		s.obstacles[at(name)] = Scenarios.make_obstacle(&"rocher", true, true, false)
	add_enemy(s, 1, &"encensoir", "D6")
	add_enemy(s, 2, &"encensoir", "C7")
	finish(s)
	check(s.unit(1).cell != s.unit(2).cell, "cases distinctes")
	check(s.unit_at(s.unit(1).cell) == s.unit(1), "le premier occupe sa case")
	check(s.unit_at(s.unit(2).cell) == s.unit(2), "le second occupe la sienne")


func test_objectif_prioritaire() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"bec", "D2")
	s.units.append(Scenarios.make_unit(5, &"objectif", at("A2")))
	s.unit(5).hp_max = 27
	s.unit(5).hp = 27
	s.objective_id = 5
	equal(Planner.forecast(s).actions[0].target_id, 5, "objectif vivant visé")
	finish(s)
	equal(s.hero().hp, 54, "héroïne épargnée")
	s.unit(5).hp = 1
	finish(s)
	equal(Planner.forecast(s).actions[0].target_id, 0, "objectif détruit : héroïne")


func test_diagnostic_cloche_bloque_le_tir() -> void:
	var s: CombatState = Scenarios.build(Scenarios.DIAGNOSTIC)
	var f: Forecast = Planner.forecast(s)
	equal(f.action_of(1).type, EnemyAction.SPARK, "Bec D2 bloqué par la Cloche en D6")
	equal(f.action_of(2).type, EnemyAction.SHOT, "Bec G8 tire")
	equal(f.action_of(3).type, EnemyAction.CHARGE, "la Cloche charge ensuite")
	equal(f.state.hero().hp, 33, "54 - 9 - 3 - 9")


func test_diagnostic_sans_cloche_tirs_convergents() -> void:
	var s: CombatState = Scenarios.build(Scenarios.DIAGNOSTIC_OPEN)
	var f: Forecast = Planner.forecast(s)
	equal(f.action_of(1).type, EnemyAction.SHOT, "Bec D2 tire")
	equal(f.action_of(2).type, EnemyAction.SHOT, "Bec G8 tire")
	equal(f.state.hero().hp, 36, "deux fois 9 dégâts")
	var counts: Dictionary = Intent.threat_counts(Intent.present_all(f, s))
	equal(counts[at("D8")], 2, "deux menaces sur D8")
	equal(counts[at("D4")], 1, "une menace sur la colonne D")
	var alone: Dictionary = Intent.threat_counts(Intent.present_all(f, s), 2)
	check(not alone.has(at("D4")) and alone[at("F8")] == 1, "inspection individuelle")


func test_apercu_identique_a_la_resolution() -> void:
	# 40 combats pseudo-aléatoires par carte : l'annonce doit toujours être ce qui arrive.
	var compared: int = 0
	for scenario: StringName in Scenarios.MAPS:
		for seed_value: int in range(40):
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = seed_value
			var session: Session = Session.new(SaveStore.new(TEST_FOLDER.path_join("comparaison")))
			session.start(scenario, 3 + seed_value % 2)
			for turn: int in range(8):
				for i: int in range(3):
					var skill: StringName = CombatCommand.ALL[rng.randi_range(0, 3)]
					var cells: Array[Vector2i] = Rules.valid_cells(session.state, skill)
					if cells.is_empty():
						continue
					var before: String = session.state.fingerprint()
					var p: Session.Preview = session.preview(skill, cells[rng.randi_range(0, cells.size() - 1)])
					equal(session.state.fingerprint(), before, "aperçu sans effet")
					session.confirm(p)
					equal(session.state.fingerprint(), p.state_after.fingerprint(), "commande")
					if not session.state.is_over():
						equal(session.forecast().state.fingerprint(), p.after.state.fingerprint(), "prévision")
				if session.state.is_over():
					break
				var expected: String = session.forecast().state.fingerprint()
				var announced: Array[Dictionary] = session.forecast().events
				equal(session.end_turn(), announced, "événements annoncés")
				equal(session.state.fingerprint(), expected, "phase ennemie")
				compared += 1
				_check_positions(session.state)
	check(compared > 300, "assez de tours comparés (%d)" % compared)


func _check_positions(s: CombatState) -> void:
	var seen: Dictionary = {}
	for u: UnitState in s.units:
		if u.hp > 0:
			check(not seen.has(u.cell) and not s.obstacles.has(u.cell), "case partagée")
			seen[u.cell] = true
