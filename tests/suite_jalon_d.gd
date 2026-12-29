extends "res://tests/suite_base.gd"

const Dungeons := preload("res://scripts/core/dungeons.gd")
const Spawn := preload("res://scripts/core/spawn_rules.gd")
const Push := preload("res://scripts/core/push_resolver.gd")
const Talents := preload("res://scripts/core/talents.gd")
const MetaState := preload("res://scripts/core/meta_state.gd")
const RunRules := preload("res://scripts/core/run_rules.gd")


func test_denombrement_injectif() -> void:
	equal(Spawn.count_injective(2, 6), 30, "deux ennemis")
	equal(Spawn.count_injective(3, 6), 120, "trois ennemis")
	var issues: Array[String] = Spawn.validate_lists()
	equal(issues.size(), 0, "listes livrées valides")


func test_collision_table() -> void:
	var s: CombatState = empty_state("D8")
	var u: UnitState = add_enemy(s, 1, &"cloche", "D6")
	s.obstacles[at("D5")] = Scenarios.make_obstacle(&"rocher", true, true, false)
	var plan: Dictionary = Push.preview(s, u, Vector2i(0, -1), 1, 2)
	equal(plan["path"].size(), 0, "mur immédiat")
	equal(plan["collision"], 2, "coefficient 2")
	plan = Push.preview(s, u, Vector2i(0, -1), 2, 2)
	equal(plan["collision"], 4, "deux cases bloquées")
	s.obstacles.clear()
	s.obstacles[at("D4")] = Scenarios.make_obstacle(&"rocher", true, true, false)
	plan = Push.preview(s, u, Vector2i(0, -1), 2, 2)
	equal(plan["path"].size(), 1, "une case libre")
	equal(plan["collision"], 2, "reste une case")
	s.obstacles.clear()
	plan = Push.preview(s, u, Vector2i(0, -1), 2, 2)
	equal(plan["path"].size(), 2, "deux cases libres")
	equal(plan["collision"], 0, "aucune collision")
	add_enemy(s, 2, &"bec", "D5")
	plan = Push.preview(s, u, Vector2i(0, -1), 2, 2)
	equal(plan["hit_id"], 2, "unité percutée")
	equal(plan["collision"], 4, "cible")
	equal(plan["collateral"], 6, "collatéral")


func test_marche_puis_attaque() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"bec", "A2")
	s.obstacles[at("B2")] = Scenarios.make_obstacle(&"rocher", true, true, false)
	var action: EnemyAction = Planner.forecast(s).actions[0]
	check(action.path.size() <= 2, "pas plus de 2 PM")
	check(action.type in [EnemyAction.SHOT, EnemyAction.STEP, EnemyAction.MARK, EnemyAction.SPARK], "une action principale")
	finish(s)
	check(s.unit(1).cell != at("A2") or action.type != EnemyAction.STEP, "a pu marcher")


func test_grappin_distances() -> void:
	var s: CombatState = empty_state("D8")
	s.spells = [&"grappin", &"braise"]
	add_enemy(s, 1, &"bec", "D7")
	check(reason(s, &"grappin", "D7").contains("commence"), "distance 1 trop près")
	s.unit(1).cell = at("D6")
	check(act(s, &"grappin", "D6"), "distance 2")
	equal(s.unit(1).cell, at("D7"), "attiré d'une case")
	equal(Rules.range_cells(s, &"grappin").size() > 0, true, "portée visible sans cible utile")


func test_onde_contre_rocher() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"cloche", "D6")
	s.obstacles[at("D5")] = Scenarios.make_obstacle(&"rocher", true, true, false)
	check(act(s, &"onde", "D6"), "Onde")
	equal(s.unit(1).hp, 18, "6 + collision 6")
	equal(s.unit(1).cell, at("D6"), "bloquée")


func test_arbre_budget_et_migration() -> void:
	var meta: MetaState = MetaState.empty()
	meta.points = 20
	check(Talents.buy(meta, "V1"), "V1")
	check(Talents.buy(meta, "I2"), "I2")
	check(Talents.buy(meta, "H1"), "H1")
	check(Talents.buy(meta, "H2"), "H2")
	check(Talents.buy(meta, "P3"), "P3")
	check(Talents.buy(meta, "P2"), "P2")
	check(Talents.buy(meta, "I1"), "I1")
	check(Talents.equip(meta, "V1", 1), "V1 équipé")
	check(Talents.equip(meta, "I2", 1), "I2 équipé")
	check(Talents.equip(meta, "H1", 1), "H1 équipé")
	check(Talents.equip(meta, "H2", 1), "H2 équipé")
	check(Talents.equip(meta, "P3", 1), "P3 équipé")
	check(Talents.equip(meta, "P2", 1), "P2 équipé")
	check(Talents.equip(meta, "I1", 1), "I1 équipé")
	check(Talents.budget_used(meta) > 8, "équipement au-delà de l'ancien plafond")
	meta.nodes = ["souffle", "onde"]
	meta.levels.clear()
	meta.equipped.clear()
	meta.migrated_d = false
	Talents.migrate_legacy(meta)
	equal(Talents.acquired(meta, "V1"), 1, "Souffle vers V1")
	equal(Talents.acquired(meta, "I2"), 1, "Onde longue vers I2")
	Talents.migrate_legacy(meta)
	equal(Talents.acquired(meta, "V1"), 1, "migration sans doublon")
	equal(Talents.IDS.size(), 42, "42 nœuds")


func test_m1_couts() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"encensoir", "A1")
	s.bonus["m1"] = 1
	equal(Rules.move_cost(s, 1), 1, "1 case")
	equal(Rules.move_cost(s, 2), 1, "2 cases")
	equal(Rules.move_cost(s, 3), 2, "3 cases")
	equal(Rules.move_cost(s, 4), 3, "4 cases")
	check(act(s, &"pas", "D7"), "première case")
	equal(s.ap, 2, "1 PA")
	check(act(s, &"pas", "D6"), "deuxième case offerte")
	equal(s.ap, 2, "toujours 2 PA")


func test_placement_reproductible() -> void:
	var order: Array[StringName] = [Dungeons.KILN, Dungeons.MARSH]
	var a: CombatState = Dungeons.build(Dungeons.KILN, 0, order, 11, 2)
	var b: CombatState = Dungeons.build(Dungeons.KILN, 0, order, 11, 2)
	equal(a.unit(1).cell, b.unit(1).cell, "même graine, même case")
	equal(a.unit(1).id, 1, "identifiant stable")
	equal(a.unit(9), null, "pas de gardien au Four")
	var seen: Dictionary = {}
	for seed_value: int in range(20):
		var s: CombatState = Dungeons.build(Dungeons.MARSH, 1, order, seed_value, 2)
		for u: UnitState in s.enemies():
			check(s.obstacles.has(u.cell) == false, "pas sur un rocher")
			check(not seen.has("%d/%s" % [seed_value, u.cell]), "cases distinctes")
			seen["%d/%s" % [seed_value, u.cell]] = true
	var seuil: CombatState = Dungeons.build(Dungeons.THRESHOLD, 0, order, 3, 2)
	equal(seuil.unit(9).cell, at("D1"), "Gardien fixe")


func test_cent_graines_par_salle() -> void:
	var order: Array[StringName] = [Dungeons.KILN, Dungeons.MARSH]
	var rooms: Array = [
		[Dungeons.KILN, 0], [Dungeons.KILN, 1], [Dungeons.MARSH, 0], [Dungeons.MARSH, 1],
		[Dungeons.THRESHOLD, 0],
	]
	for pair: Array in rooms:
		var seen: Dictionary = {}
		for seed_value: int in range(100):
			var a: CombatState = Dungeons.build(pair[0], pair[1], order, seed_value, 2)
			var key: String = ""
			var occupied: Dictionary = {}
			for u: UnitState in a.enemies():
				if u.kind == CombatState.GUARDIAN:
					equal(u.cell, at("D1"), "Gardien fixe")
					continue
				check(a.obstacles.has(u.cell) == false, "pas sur un rocher")
				check(not occupied.has(u.cell), "cases distinctes")
				occupied[u.cell] = true
				key += "%d:%s;" % [u.id, IsoGrid.cell_name(u.cell)]
			if seed_value < 8:
				var b: CombatState = Dungeons.build(pair[0], pair[1], order, seed_value, 2)
				equal(a.fingerprint(), b.fingerprint(), "reproductible")
			seen[key] = true
		check(seen.size() >= 1, "au moins une disposition")
		if pair[0] != Dungeons.THRESHOLD:
			check(seen.size() > 1, "variété %s %d" % [pair[0], pair[1]])


func test_listes_invalides() -> void:
	var issues: Array[String] = Spawn.validate_lists()
	equal(issues.size(), 0, "listes livrées")
	equal(Spawn.count_injective(2, 6), 30, "30")
	equal(Spawn.count_injective(3, 6), 120, "120")


func test_bec_annonce_puis_tir_puissant() -> void:
	var s: CombatState = empty_state("D8")
	add_enemy(s, 1, &"bec", "D4")
	var first: EnemyAction = Planner.forecast(s).actions[0]
	equal(first.type, EnemyAction.MARK, "annonce")
	check(first.delayed, "tir puissant annoncé")
	finish(s)
	equal(s.hero().hp, 54, "annonce sans dégât")
	equal(Planner.forecast(s).actions[0].type, EnemyAction.HEAVY, "résolution")
	finish(s)
	equal(s.hero().hp, 39, "15 physiques")


func test_hook_overlay_sans_cible() -> void:
	var s: CombatState = empty_state("D8")
	s.spells = [&"grappin", &"braise"]
	var overlay: Dictionary = Rules.range_overlay(s, &"grappin")
	check(overlay["reach"].size() > 0, "portée visible")
	check(overlay["too_close"].has(at("D7")), "case trop proche")
	check(not overlay["usable"].has(at("D7")), "lancement à vide interdit")


func test_s6_trois_sorts() -> void:
	var r := RunRules.begin(4, 0, 0, {"s6": 1})
	RunRules.choose_order(r, Dungeons.KILN)
	check(RunRules.choose_spells(r, &"braise", &"onde", &"rafale"), "trois sorts")
	equal(r.spells.size(), 3, "S6")
	check(RunRules.choose_spells(r, &"braise", &"grappin"), "retour à deux")
	equal(r.spells.size(), 2, "S6 retiré du loadout")


func test_sauvegarde_v3() -> void:
	var folder: String = fresh_folder("migd")
	var store: SaveStore = SaveStore.new(folder)
	var body: Dictionary = {
		"version": 3, "combat": null, "run": null,
		"progression": {"guide": {}, "meta": {
			"points": 0, "nodes": ["souffle"], "full_intents": false,
			"families": {"four": {"met": 0, "wins": 0}, "marais": {"met": 0, "wins": 0}, "seuil": {"met": 0, "wins": 0}},
			"achievements": [], "measures": {"turns": 0, "damage": 0, "intents": 0, "braise": 0, "onde": 0},
		}},
	}
	var file: FileAccess = FileAccess.open(store.main_path(), FileAccess.WRITE)
	file.store_string(JSON.stringify(body))
	file.close()
	var loaded: Dictionary = store.read()
	equal(Talents.acquired(loaded["meta"], "V1"), 1, "V1 migré")
	var again: Dictionary = store.read()
	equal(Talents.acquired(again["meta"], "V1"), 1, "seconde lecture identique")
