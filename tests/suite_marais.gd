extends "res://tests/suite_base.gd"


func test_crabe_pousse_et_bloque() -> void:
	var s: CombatState = empty_state("D5")
	add_enemy(s, 1, &"crabe", "D4")
	var actions: Array[EnemyAction] = finish(s)
	equal(actions[0].type, EnemyAction.PUSH, "pousse au contact")
	equal(s.hero().hp, 48, "6 dégâts")
	equal(s.hero().cell, at("D7"), "recul de deux cases")
	s = empty_state("D8")
	add_enemy(s, 1, &"crabe", "D7")
	s.obstacles[at("D9")] = Scenarios.make_obstacle(&"rocher", true, true, false)
	finish(s)
	equal(s.hero().hp, 36, "6 + collision 12")
	equal(s.hero().cell, at("D8"), "pas de recul")


func test_heron_marque_puis_frappe() -> void:
	var s: CombatState = empty_state("D5")
	var heron: UnitState = add_enemy(s, 1, &"heron", "D2")
	equal(finish(s)[0].type, EnemyAction.MARK, "marque d'abord")
	equal(heron.mark, at("D5"), "case actuelle")
	equal(s.hero().hp, 51, "éclaboussure de pose")
	s.hero().cell = at("C5")
	equal(finish(s)[0].type, EnemyAction.SLAM, "frappe la marque")
	equal(s.hero().hp, 51, "frappe vide si l'héroïne a bougé")
	s.hero().cell = at("D5")
	equal(finish(s)[0].type, EnemyAction.MARK, "remarque ensuite")
	equal(finish(s)[0].type, EnemyAction.FAN, "puis frappe l'éventail")
	equal(s.hero().hp, 39, "3 d'éclaboussure puis 9 d'éventail")
	s = empty_state("D5")
	add_enemy(s, 1, &"heron", "D2")
	finish(s)
	var view: Dictionary = Intent.present(Planner.forecast(s).action_of(1), 0)
	check(view["danger"].has(at("D5")), "danger posé visible au niveau 0")
	equal(view["short"], "?", "chiffre masqué")
	s.units.erase(s.unit(1))
	equal(s.unit(1), null, "la marque part avec le héron")


func test_lotus_bouclier() -> void:
	var s: CombatState = empty_state("A9")
	var crab: UnitState = add_enemy(s, 1, &"crabe", "C3")
	crab.hp = 3
	add_enemy(s, 2, &"heron", "E3")
	add_enemy(s, 3, &"lotus", "D3")
	equal(finish(s)[2].type, EnemyAction.SHIELD, "lotus protège")
	equal(crab.shield, 12, "bouclier renforcé")
	equal(s.unit(2).shield, 0, "un seul protégé")
	var events: Array[Dictionary] = []
	Rules.hurt(s, crab, 2, true, events)
	equal(crab.hp, 3, "bouclier absorbe")
	equal(crab.shield, 10, "bouclier entamé")
	s.unit(3).hp = 1
	Rules.hurt(s, s.unit(3), 9, true, events)
	# Le crabe n'est plus protégé : le lotus est mort avant de reposer le bouclier.
	equal(crab.shield, 0, "bouclier retiré à la mort du lotus")


func test_lotus_frappe_sans_allie() -> void:
	var s: CombatState = empty_state("D5")
	add_enemy(s, 1, &"lotus", "D4")
	equal(finish(s)[0].type, EnemyAction.INCENSE, "trait magique")
	equal(s.hero().hp, 48, "6 dégâts")


func test_vapeur_inutile_contre_les_marais() -> void:
	var s: CombatState = empty_state("D6")
	add_enemy(s, 1, &"heron", "D2")
	s.terrain[at("D4")] = CombatState.STEAM
	equal(finish(s)[0].type, EnemyAction.MARK, "le héron marque malgré la vapeur")


func test_apercu_identique_sur_les_salles() -> void:
	var compared: int = 0
	var places: Array[StringName] = [Dungeons.KILN, Dungeons.MARSH, Dungeons.THRESHOLD]
	for place: StringName in places:
		for room: int in range(Dungeons.room_count(place)):
			for seed_value: int in range(8):
				var rng: RandomNumberGenerator = RandomNumberGenerator.new()
				rng.seed = seed_value + room * 17
				var order: Array[StringName] = [Dungeons.KILN, Dungeons.MARSH]
				if seed_value % 2 == 1:
					order = [Dungeons.MARSH, Dungeons.KILN]
				var s: CombatState = Dungeons.build(place, room, order, seed_value, 2)
				for turn: int in range(6):
					for i: int in range(3):
						var skill: StringName = CombatCommand.ALL[rng.randi_range(0, 3)]
						var cells: Array[Vector2i] = Rules.valid_cells(s, skill)
						if cells.is_empty():
							continue
						var before: String = s.fingerprint()
						var cmd: CombatCommand = CombatCommand.make(skill, cells[rng.randi_range(0, cells.size() - 1)], s.revision)
						var copy: CombatState = s.clone()
						Rules.execute(copy, cmd)
						equal(s.fingerprint(), before, "aperçu sans effet")
						Rules.execute(s, cmd)
						equal(s.fingerprint(), copy.fingerprint(), "même commande")
						if s.is_over():
							break
					if s.is_over():
						break
					var forecast: Forecast = Planner.forecast(s)
					var announced: String = forecast.state.fingerprint()
					finish(s)
					equal(s.fingerprint(), announced, "phase ennemie %s %d" % [place, room])
					compared += 1
	check(compared > 40, "assez de tours comparés (%d)" % compared)


const Dungeons := preload("res://scripts/core/dungeons.gd")
