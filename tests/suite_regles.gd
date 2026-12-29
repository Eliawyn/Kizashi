extends "res://tests/suite_base.gd"


func test_etat_initial() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING)
	equal(s.hero().cell, at("D8"), "héroïne")
	equal(s.hero().hp, 54, "PV héroïne")
	equal(s.unit(1).cell, at("D2"), "Bec")
	equal(s.unit(1).hp, 21, "PV Bec")
	equal(s.terrain, {at("D5"): CombatState.FIRE}, "sol ardent")
	equal(s.ap, 3, "PA")
	for name: String in ["B3", "C4", "E6", "F7"]:
		check(s.obstacles[at(name)]["blocks_move"] and s.obstacles[at(name)]["blocks_sight"], name)


func test_deplacement_minimal_et_cout() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING)
	var verdict: Dictionary = Rules.check(s, CombatCommand.make(&"pas", at("E7"), 0))
	equal(verdict["cost"], 2, "coût vers E7")
	equal(verdict["path"], [at("D7"), at("E7")] as Array[Vector2i], "nord avant est")
	check(act(s, &"pas", "E7"), "déplacement")
	equal(s.ap, 1, "PA restants")
	equal(s.hero().cell, at("E7"), "arrivée")
	# F7 est un rocher : G7 depuis E7 demande un détour de 4.
	check(reason(s, &"pas", "G7").begins_with("Trop loin : 4 PA"), "détour autour du rocher")


func test_deplacement_refuse() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING)
	check(reason(s, &"pas", "D4").begins_with("Trop loin"), "chemin trop coûteux")
	check(reason(s, &"pas", "D2").begins_with("Case occupée"), "case occupée")
	check(reason(s, &"pas", "E6").contains("rocher"), "obstacle")
	check(reason(s, &"pas", "D8").contains("se cibler"), "autociblage")
	var outside: Dictionary = Rules.check(s, CombatCommand.make(&"pas", Vector2i(3, 9), 0))
	equal(outside["reason"], "Hors de la grille.", "hors grille")
	equal(Rules.check(s, CombatCommand.make(&"braise", Vector2i(-1, 7), 0))["ok"], false, "colonne -1")
	var before: String = s.fingerprint()
	equal(Rules.execute(s, CombatCommand.make(&"pas", at("D4"), 0)).size(), 0, "aucun événement")
	equal(s.fingerprint(), before, "état inchangé après refus")


func test_aucun_chemin() -> void:
	var s: CombatState = empty_state("A1")
	for name: String in ["B1", "A2"]:
		s.obstacles[at(name)] = Scenarios.make_obstacle(&"rocher", true, true, false)
	check(reason(s, &"pas", "C1").begins_with("Aucun chemin"), "héroïne enclavée")


func test_baton() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"cloche", "D7")
	check(reason(s, &"baton", "D6") != "", "non adjacent")
	check(reason(s, &"baton", "C8").begins_with("Aucun ennemi"), "case vide")
	check(act(s, &"baton", "D7"), "premier coup")
	check(act(s, &"baton", "D7"), "second coup : le bâton se répète")
	equal(s.unit(1).hp, 18, "6 + 6 dégâts")
	equal(s.ap, 1, "1 PA par coup")


func test_resistances_et_minimum_zero() -> void:
	var s: CombatState = empty_state("D8")
	var bell: UnitState = add_enemy(s, 1, &"cloche", "D7")
	bell.res_phys = 1
	bell.res_mag = 5
	act(s, &"baton", "D7")
	equal(bell.hp, 25, "physique 6 - 1")
	act(s, &"braise", "D7")
	equal(bell.hp, 18, "magique 12 - 5")
	s.hero().res_phys = 2
	finish(s)
	equal(s.hero().hp, 47, "charge 9 - 2")


func test_sorts_portee_ligne_et_cible() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING)
	check(reason(s, &"onde", "D3").begins_with("Hors de portée"), "Onde limitée à 4")
	check(reason(s, &"braise", "E7").contains("ligne droite"), "diagonale refusée")
	check(reason(s, &"braise", "D8").contains("se cibler"), "autociblage")
	s.hero().cell = at("D7")
	check(reason(s, &"braise", "D1").contains("Ligne coupée en D2 par Bec"), "personnage intermédiaire")
	s.hero().cell = at("E8")
	check(reason(s, &"braise", "E5").contains("Ligne coupée en E6"), "rocher intermédiaire")
	check(reason(s, &"braise", "E6").contains("rocher"), "rocher ciblé")


func test_toutes_les_cases_valides() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING)
	equal(Rules.valid_cells(s, &"onde").size(), 11, "Onde : 4 nord, 1 sud, 3 est, 3 ouest")
	equal(Rules.valid_cells(s, &"braise").size(), 13, "Braise : 6 nord, 1 sud, 3 est, 3 ouest")


func test_sort_unique_par_tour_et_troisieme_pa() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING)
	check(act(s, &"braise", "D2"), "Braise")
	equal(s.ap, 1, "reste 1 PA")
	check(reason(s, &"onde", "D5").contains("coûte 2 PA"), "3 PA : second sort refusé")
	var rich: CombatState = Scenarios.build(Scenarios.LEARNING, 6)
	act(rich, &"onde", "D6")
	check(reason(rich, &"onde", "D7").contains("déjà servi"), "même sort refusé malgré les PA")


func test_double_validation() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING, 9)
	var cmd: CombatCommand = CombatCommand.make(&"pas", at("D7"), s.revision)
	equal(Rules.execute(s, cmd).size(), 1, "première validation")
	var after: String = s.fingerprint()
	equal(Rules.execute(s, cmd).size(), 0, "seconde validation refusée")
	equal(s.fingerprint(), after, "PA payés une seule fois")


func test_reactions_dans_les_deux_ordres() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING, 4)
	act(s, &"onde", "D5")
	equal(s.terrain[at("D5")], CombatState.STEAM, "feu puis eau")
	var other: CombatState = empty_state("D8")
	other.ap = 4
	other.ap_max = 4
	add_enemy(other, 1, &"encensoir", "A1")
	act(other, &"onde", "D6")
	equal(other.terrain[at("D6")], CombatState.WATER, "eau posée")
	act(other, &"braise", "D6")
	equal(other.terrain[at("D6")], CombatState.STEAM, "eau puis feu")
	equal(other.terrain.size(), 1, "les deux éléments sont consommés")


func test_reaction_sous_une_unite() -> void:
	var s: CombatState = empty_state("D8")
	var bell: UnitState = add_enemy(s, 1, &"cloche", "D6")
	s.terrain[at("D6")] = CombatState.WATER
	act(s, &"braise", "D6")
	equal(bell.hp, 18, "dégâts directs une seule fois")
	equal(s.terrain[at("D6")], CombatState.STEAM, "vapeur sous l'unité")
	var plain: CombatState = empty_state("D8")
	add_enemy(plain, 1, &"cloche", "D6")
	act(plain, &"braise", "D6")
	equal(plain.terrain.size(), 0, "pas de feu posé sous une unité")


func test_vapeur_non_cumulable_et_ciblable() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"cloche", "A1")
	s.terrain[at("D6")] = CombatState.STEAM
	check(act(s, &"onde", "D6"), "la case de vapeur reste ciblable")
	equal(s.terrain[at("D6")], CombatState.STEAM, "pas de cumul")
	equal(s.ap, 1, "coût payé")


func test_vapeur_bloque_la_vue_pas_la_marche() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"cloche", "D5")
	s.terrain[at("D6")] = CombatState.STEAM
	check(reason(s, &"braise", "D5").contains("la vapeur"), "vue coupée")
	equal(reason(s, &"pas", "D6"), "", "marche permise")
	s.terrain[at("D7")] = CombatState.STEAM
	s.unit(1).cell = at("D7")
	equal(reason(s, &"baton", "D7"), "", "contact permis dans la vapeur")


func test_terrain_sans_degats_passifs() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"encensoir", "A1")
	s.terrain[at("D7")] = CombatState.FIRE
	act(s, &"pas", "D7")
	finish(s)
	equal(s.hero().hp, 54, "aucun dégât du feu au sol")
	equal(s.terrain[at("D7")], CombatState.FIRE, "le feu reste")


func test_ordre_braise_puis_onde_a_4_pa() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING, 4)
	check(act(s, &"braise", "D2"), "Braise")
	check(act(s, &"onde", "D5"), "Onde")
	finish(s)
	equal(s.unit(1).hp, 9, "PV du Bec")
	equal(s.hero().hp, 51, "étincelle de repli après la vapeur")
	var inverse: CombatState = Scenarios.build(Scenarios.LEARNING, 4)
	act(inverse, &"onde", "D5")
	check(reason(inverse, &"braise", "D2").contains("Ligne coupée en D5 par la vapeur"), "ordre inverse")


func test_victoire() -> void:
	var s: CombatState = Scenarios.build(Scenarios.LEARNING, 9)
	s.unit(1).hp = 4
	var events: Array[Dictionary] = Rules.execute(s, CombatCommand.make(&"braise", at("D2"), 0))
	equal(s.phase, CombatState.VICTORY, "phase")
	equal(s.unit(1), null, "unité retirée")
	equal(events[-1]["type"], &"end", "événement de fin")
	check(reason(s, &"pas", "D7").contains("terminé"), "plus aucune commande")


func test_defaite_arret_immediat() -> void:
	var s: CombatState = Scenarios.build(Scenarios.DIAGNOSTIC_OPEN)
	s.hero().hp = 3
	var actions: Array[EnemyAction] = finish(s)
	equal(s.phase, CombatState.DEFEAT, "phase")
	equal(s.hero().hp, 0, "PV plancher")
	equal(actions.size(), 1, "les ennemis suivants n'agissent pas")
	equal(s.turn, 1, "pas de tour suivant")


func test_proprietes_obstacle_independantes() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"encensoir", "A1")
	s.obstacles[at("D7")] = Scenarios.make_obstacle(&"cloture", true, false, true)
	check(reason(s, &"pas", "D7") != "", "la clôture bloque la marche")
	check(Rules.has_sight(s, at("D8"), at("D6")), "elle laisse passer la vue")
	s.obstacles[at("D7")] = Scenarios.make_obstacle(&"rideau", false, true, false)
	equal(reason(s, &"pas", "D7"), "", "le rideau laisse marcher")
	check(not Rules.has_sight(s, at("D8"), at("D6")), "il coupe la vue")
