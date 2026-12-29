extends "res://tests/suite_base.gd"


func _digits_or_cells(text: String) -> bool:
	var regex: RegEx = RegEx.create_from_string("[0-9]|\\b[A-G][1-9]\\b|Héroïne")
	return regex.search(text) != null


func test_niveau_0_masque_tout() -> void:
	for scenario: StringName in Scenarios.MAPS:
		var s: CombatState = Scenarios.build(scenario, 0, 0)
		var views: Dictionary = Intent.present_all(Planner.forecast(s), s)
		var reference: Dictionary = views[1]
		for id: int in views:
			equal(views[id], reference, "toutes les intentions se ressemblent")
			equal(views[id]["icon"], &"inconnu", "icône")
			equal(views[id]["tone"], Intent.TONE_NEUTRAL, "couleur neutre")
			equal(views[id]["to"], IsoGrid.INVALID, "arrivée masquée")
			check(not _digits_or_cells(views[id]["short"] + views[id]["long"]), "textes")
		equal(Intent.threat_counts(views), {}, "aucune case menacée")


func test_niveau_1_type_seulement() -> void:
	var s: CombatState = Scenarios.build(Scenarios.DIAGNOSTIC, 0, 1)
	var views: Dictionary = Intent.present_all(Planner.forecast(s), s)
	equal(views[2]["short"], "Tir", "type du Bec")
	equal(views[3]["short"], "Charge", "type de la Cloche")
	for id: int in views:
		check(not _digits_or_cells(views[id]["short"] + views[id]["long"]), "ni cible ni chiffre")
		equal(views[id]["target"], IsoGrid.INVALID, "cible masquée")
		equal(views[id]["from"], IsoGrid.INVALID, "trajet masqué")
	equal(Intent.threat_counts(views), {}, "aucune case menacée")


func test_niveau_2_complet() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING)
	var view: Dictionary = Intent.present_all(Planner.forecast(s), s)[1]
	equal(view["short"], "Tir 9", "type et chiffre")
	equal(view["danger"], [at("D4"), at("D5"), at("D6"), at("D7"), at("D8")] as Array[Vector2i],
		"D4 à D8 hachurés")
	check(view["long"].contains("Héroïne en D8"), "cible")


func test_changements_et_sons_masques() -> void:
	for level: int in range(3):
		var s: CombatState = Scenarios.build(Scenarios.LEARNING, 0, level)
		var before: Forecast = Planner.forecast(s)
		act(s, &"onde", "D5")
		var after: Forecast = Planner.forecast(s)
		var lines: Array[String] = Intent.visible_changes(before, after, s)
		equal(Intent.shot_interrupted(before, after, s), level >= 1, "son au niveau %d" % level)
		equal(Intent.predicted_hero_hp(after, s), 51 if level == 2 else -1, "PV annoncés")
		if level == 0:
			equal(lines.size(), 0, "aucun changement signalé")
		elif level == 1:
			equal(lines, ["Bec : Tir → Étincelle"] as Array[String], "type seul")
		else:
			equal(lines, ["Bec : Tir 9 → Étincelle 3"] as Array[String], "détail")


func test_homonymes_distingues_par_leur_case() -> void:
	var s: CombatState = Scenarios.build(Scenarios.DIAGNOSTIC_OPEN)
	equal([s.short_name(0), s.short_name(1)], ["Héroïne", "Bec D2"], "deux Becs")
	equal(Scenarios.build(Scenarios.LEARNING).short_name(1), "Bec", "un seul Bec")


func test_habitudes_reservees_au_niveau_2() -> void:
	var s: CombatState = Scenarios.build(Scenarios.REINFORCED)
	for u: UnitState in s.enemies():
		equal(Intent.habits(u, 0) + Intent.habits(u, 1), "", "masqué")
		check(Intent.habits(u, 2) != "", "révélé")


func test_connaissance_ne_change_pas_les_decisions() -> void:
	for scenario: StringName in Scenarios.MAPS:
		var results: Array[String] = []
		for level: int in range(3):
			var s: CombatState = Scenarios.build(scenario, 0, level)
			finish(s)
			s.knowledge.clear()
			results.append(s.fingerprint())
		check(results[0] == results[1] and results[1] == results[2], String(scenario))
