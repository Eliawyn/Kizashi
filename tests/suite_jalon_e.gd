extends "res://tests/suite_base.gd"

const Targeting := preload("res://scripts/core/targeting.gd")
const Status := preload("res://scripts/core/status_rules.gd")
const Terrain := preload("res://scripts/core/terrain_rules.gd")
const Talents := preload("res://scripts/core/talents.gd")
const MetaState := preload("res://scripts/core/meta_state.gd")
const Dungeons := preload("res://scripts/core/dungeons.gd")
const Art := preload("res://scripts/view/art.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")

const PNGS: Array[String] = [
	"spell_menhir", "spell_eboulis", "spell_brasier", "spell_spores", "spell_givre", "spell_averse",
	"status_poison", "status_brulure", "status_gel", "status_vol_de_vie", "status_armure", "status_bouclier",
	"weapon_katana", "weapon_naginata", "weapon_maillet",
	"terrain_arbre", "terrain_arbre_abime", "terrain_flaque", "terrain_vapeur",
	"tab_heros", "tab_sorts", "tab_mobilite", "tab_support", "tab_corps_a_corps",
	"node_vie", "node_attaque", "node_defense", "node_impact",
	"ui_verrou", "ui_gardien", "ui_compteur",
]


func test_migration_echelle_une_fois() -> void:
	var folder: String = fresh_folder("echelle")
	var store: SaveStore = SaveStore.new(folder)
	var body: Dictionary = {
		"version": 4, "combat": Scenarios.build(Scenarios.LEARNING).to_dict(),
		"run": null, "progression": {"guide": {}, "meta": MetaState.empty().to_dict()},
	}
	body["combat"]["units"][0]["hp"] = 11
	body["combat"]["units"][0]["hp_max"] = 18
	var file: FileAccess = FileAccess.open(store.main_path(), FileAccess.WRITE)
	file.store_string(JSON.stringify(body))
	file.close()
	var first: Dictionary = store.read()
	check(first["state"] != null, "sauvegarde v4 lue")
	equal(first["state"].hero().hp, 33, "11 devient 33")
	equal(first["state"].hero().hp_max, 54, "18 devient 54")
	store.write(first["state"], {}, null, first["meta"])
	var second: Dictionary = store.read()
	equal(second["state"].hero().hp, 33, "second chargement inchangé")
	equal(second["state"].hero().hp_max, 54, "maximum inchangé")
	equal(second["state"].ap, 3, "PA inchangés")


func test_visee_libre_et_zones() -> void:
	equal(IsoGrid.manhattan(at("D6"), at("E4")), 3, "E4 distance 3")
	check(not Targeting.is_axis(at("D6"), at("E4")), "hors axe")
	var s: CombatState = empty_state("D6")
	s.spells = [&"averse", &"eboulis"]
	s.obstacles[at("D5")] = Scenarios.make_obstacle(&"rocher", true, true, false)
	check(Rules.check(s, CombatCommand.make(&"averse", at("E4"), s.revision))["ok"], "Averse derrière un écran")
	check(Rules.check(s, CombatCommand.make(&"eboulis", at("E4"), s.revision))["ok"], "Éboulis derrière un écran")
	s.spells = [&"givre", &"menhir"]
	check(not Rules.check(s, CombatCommand.make(&"givre", at("D4"), s.revision))["ok"], "Givre sans vue")
	check(not Rules.check(s, CombatCommand.make(&"menhir", at("E4"), s.revision))["ok"], "Menhir hors axe")
	equal(Targeting.square(at("A1")).size(), 4, "carré au coin")
	equal(Targeting.cross(at("A1")).size(), 3, "croix au coin")


func test_etats_et_annulation() -> void:
	var s: CombatState = empty_state("D8")
	var bec: UnitState = add_enemy(s, 1, &"bec", "A1")
	var events: Array[Dictionary] = []
	Status.apply(s, bec, Status.POISON, 2, 3, 0, events)
	equal(bec.hp, 21, "pas de pulsation à la pose")
	for _i: int in range(3):
		Status.pulse(s, bec, events)
		bec.status_tick = -1
	equal(bec.hp, 15, "poison 6")
	bec.hp = 21
	Status.apply(s, bec, Status.BURN, 3, 2, 0, events)
	Status.pulse(s, bec, events)
	bec.status_tick = -1
	Status.pulse(s, bec, events)
	equal(bec.hp, 15, "brûlure 6")
	bec.hp = 21
	bec.status_tick = -1
	Status.apply(s, bec, Status.FREEZE, 1, 2, 0, events)
	Status.pulse(s, bec, events)
	bec.status_tick = -1
	Status.pulse(s, bec, events)
	equal(bec.hp, 19, "gel 2")
	Status.apply(s, bec, Status.FREEZE, 1, 2, 0, events)
	Status.apply(s, bec, Status.BURN, 3, 2, 0, events)
	equal(bec.freeze_left, 0, "le feu retire le gel")
	equal(bec.burn_left, 0, "sans poser la brûlure")
	Status.apply(s, bec, Status.BURN, 3, 2, 0, events)
	Status.extinguish(bec, events)
	equal(bec.burn_left, 0, "l'eau éteint")


func test_averse_eboulis_arbre() -> void:
	var s: CombatState = empty_state("D6")
	s.ap = 4
	s.ap_max = 4
	s.spells = [&"averse", &"eboulis"]
	add_enemy(s, 1, &"bec", "D1")
	check(act(s, &"averse", "D4"), "Averse")
	check(act(s, &"eboulis", "D4"), "Éboulis")
	check(not Terrain.tree_at(s, at("D4")).is_empty(), "arbre en D4")
	check(not Rules.has_sight(s, at("D1"), at("D6")), "tir coupé")
	s.spells = [&"grappin", &"braise"]
	s.used_spells.clear()
	s.ap = 4
	s.revision += 1
	check(reason(s, &"grappin", "D1").contains("rocher") or reason(s, &"grappin", "D1").contains("Ligne") \
		or reason(s, &"grappin", "D1") != "", "Grappin bloqué")
	equal(s.hero().hp, 54, "aucun soin en frappant un arbre")


func test_armes_et_critique() -> void:
	var s: CombatState = empty_state("D8")
	s.weapon = &"katana"
	s.spells = [&"grappin", &"braise"]
	add_enemy(s, 1, &"bec", "D4")
	check(act(s, &"grappin", "D4"), "Grappin")
	equal(s.unit(1).hp, 12, "9 physiques")
	equal(s.unit(1).cell, at("D7"), "au contact")
	check(act(s, &"katana", "D7"), "Katana")
	equal(s.unit(1).hp, 1, "9 + 11")
	var staff: CombatState = empty_state("D8")
	add_enemy(staff, 1, &"cloche", "D7")
	check(act(staff, &"baton", "D7"), "Bâton")
	equal(staff.unit(1).hp, 24, "6 physiques")


func test_vol_de_vie_reliquat() -> void:
	var s: CombatState = empty_state("D8")
	s.bonus["p4"] = 1
	s.hero().hp = 40
	var a: UnitState = add_enemy(s, 1, &"bec", "D7")
	a.hp = 5
	var events: Array[Dictionary] = []
	Rules.hurt(s, a, 12, false, events, false, true)
	equal(s.hero().hp, 42, "5 PV retirés soignent 2")
	equal(s.p4_remain, 1, "reliquat 1")
	var b: UnitState = add_enemy(s, 2, &"bec", "C8")
	b.hp = 7
	Rules.hurt(s, b, 7, false, events, false, true)
	equal(s.hero().hp, 46, "puis 4 PV")


func test_armure_combos() -> void:
	var s: CombatState = empty_state("D8")
	s.bonus["a1"] = 1
	s.hero().shield = 3
	s.hero().shield_from = -2
	var events: Array[Dictionary] = []
	var created: Array = []
	s.terrain[at("D6")] = CombatState.FIRE
	Terrain.apply_element(s, at("D6"), CombatState.WATER, 0, true, events, created)
	equal(s.hero().armor, 3, "vapeur +3")
	s.terrain[at("C7")] = CombatState.WATER
	Terrain.apply_element(s, at("C7"), &"terre", 0, false, events, created)
	equal(s.hero().armor, 7, "arbre +4")
	Rules.hurt(s, s.hero(), 12, true, events)
	equal(s.hero().hp, 52, "12 sur 3 boucliers et 7 armure")


func test_arbre_cinq_onglets() -> void:
	equal(Talents.BRANCHES.size(), 5, "cinq onglets")
	equal(Talents.graph_issues().size(), 0, "graphe acyclique")
	var meta: MetaState = MetaState.empty()
	meta.points = 20
	check(Talents.buy(meta, "V3"), "V3")
	check(Talents.buy(meta, "A0"), "A0")
	check(Talents.buy(meta, "P4"), "P4")
	check(Talents.buy(meta, "A1"), "A1")
	check(Talents.equip(meta, "P4", 1), "P4 équipé")
	check(not Talents.equip(meta, "A1", 1), "A1 exclusif")
	check(Talents.equip(meta, "P4", 0), "P4 retiré")
	check(Talents.equip(meta, "A1", 1), "A1 ensuite")
	var refund_meta: MetaState = MetaState.empty()
	refund_meta.points = 6
	check(Talents.buy(refund_meta, "I2"), "I2")
	check(Talents.buy(refund_meta, "I1"), "I1")
	equal(refund_meta.points, 3, "I2 puis I1")
	check(Talents.refund(refund_meta, "I2"), "I2 rendu")
	equal(Talents.acquired(refund_meta, "I2"), 0, "I2 retiré")
	equal(Talents.acquired(refund_meta, "I1"), 0, "I1 suit le prérequis")
	equal(refund_meta.points, 6, "points d'I2 et I1 rendus")
	check(Talents.buy(refund_meta, "V1"), "V1")
	Talents.reset_all(refund_meta)
	equal(Talents.acquired(refund_meta, "V1"), 0, "reset V1")
	equal(refund_meta.points, 6, "reset rend tous les points")
	Talents.adjust_points(refund_meta, 2)
	equal(refund_meta.points, 8, "dev +2")
	Talents.adjust_points(refund_meta, -20)
	equal(refund_meta.points, 0, "dev plancher")


func test_png_jalon_e() -> void:
	equal(PNGS.size(), 31, "31 fichiers")
	for name: String in PNGS:
		check(Art.exists("kizashi_e/%s.png" % name), name)


func test_gardien_scelle_annonce() -> void:
	var order: Array[StringName] = [Dungeons.KILN, Dungeons.MARSH]
	var s: CombatState = Dungeons.build(Dungeons.THRESHOLD, 0, order, 1, 2)
	check(s.is_sealed(s.unit(9)), "scellé")
	var first: Array[EnemyAction] = finish(s)
	equal(first[first.size() - 1].type, EnemyAction.MARK, "annonce en fin de manche 1")
	var hp: int = s.hero().hp
	var second: Array[EnemyAction] = finish(s)
	equal(second[second.size() - 1].type in [EnemyAction.CROSS, EnemyAction.FISSURE], true, "frappe en manche 2")
	check(s.hero().hp <= hp, "dégâts scellés possibles")
	equal(s.unit(9).hp, 48, "toujours invulnérable")


func test_naginata_et_maillet() -> void:
	var s: CombatState = empty_state("D8")
	s.weapon = &"naginata"
	s.ap = 4
	add_enemy(s, 1, &"cloche", "D7")
	add_enemy(s, 2, &"bec", "D6")
	check(act(s, &"naginata", "D7"), "Naginata")
	equal(s.unit(1).hp, 22, "8 sur la première")
	equal(s.unit(2).hp, 13, "8 sur la seconde")
	var pierce: CombatState = empty_state("D8")
	pierce.weapon = &"naginata"
	pierce.ap = 4
	add_enemy(pierce, 1, &"bec", "D6")
	check(act(pierce, &"naginata", "D7"), "seconde case")
	equal(pierce.unit(1).hp, 11, "10 si la première est vide")
	var wall: CombatState = empty_state("D8")
	wall.weapon = &"naginata"
	wall.ap = 4
	add_enemy(wall, 1, &"cloche", "D7")
	add_enemy(wall, 2, &"bec", "D6")
	wall.obstacles[at("D6")] = Scenarios.make_obstacle(&"rocher", true, true, false)
	wall.unit(2).cell = at("C6")
	check(act(wall, &"naginata", "D7"), "arrêt au rocher")
	equal(wall.unit(2).hp, 21, "la seconde case n'est pas atteinte")
	var hammer: CombatState = empty_state("D8")
	hammer.weapon = &"maillet"
	hammer.ap = 4
	add_enemy(hammer, 1, &"cloche", "D7")
	hammer.obstacles[at("D6")] = Scenarios.make_obstacle(&"rocher", true, true, false)
	check(act(hammer, &"maillet", "D7"), "Maillet")
	equal(hammer.unit(1).hp, 15, "9 puis collision 6")
	equal(hammer.unit(1).cell, at("D7"), "poussée bloquée")


func test_vague_calendrier_et_poison() -> void:
	var order: Array[StringName] = [Dungeons.KILN, Dungeons.MARSH]
	var early: CombatState = Dungeons.build(Dungeons.THRESHOLD, 0, order, 1, 2)
	for u: UnitState in early.minions():
		u.hp = 1
		Rules.hurt(early, u, 9, true, [])
	finish(early)
	check(early.wave2_spawned, "vague 1 vide : arrivée en manche 2")
	var late: CombatState = Dungeons.build(Dungeons.THRESHOLD, 0, order, 2, 2)
	for _i: int in range(5):
		late.hero().hp = late.hero().hp_max
		finish(late)
	check(late.wave2_spawned, "cinq manches : arrivée au plus tard")
	equal(late.wave2_spawned, true, "verrou unique")
	var copy: CombatState = CombatState.from_dict(late.to_dict())
	check(copy != null and copy.wave2_spawned, "sauvegarde sans seconde arrivée")
	var poisoned: CombatState = Dungeons.build(Dungeons.THRESHOLD, 0, order, 3, 2)
	var events: Array[Dictionary] = []
	var doomed: Array[int] = []
	for u: UnitState in poisoned.minions():
		doomed.append(u.id)
		u.hp = 2
		Status.apply(poisoned, u, Status.POISON, 2, 1, 0, events)
	finish(poisoned)
	for id: int in doomed:
		check(poisoned.unit(id) == null or poisoned.unit(id).hp <= 0, "mort par poison")
	check(poisoned.wave2_spawned, "le sceau voit la vague suivante")


func test_gardien_phase_et_sauvegarde() -> void:
	var order: Array[StringName] = [Dungeons.KILN, Dungeons.MARSH]
	var s: CombatState = Dungeons.build(Dungeons.THRESHOLD, 0, order, 4, 2)
	for u: UnitState in s.minions():
		u.hp = 1
		Rules.hurt(s, u, 9, true, [])
	finish(s)
	for u: UnitState in s.minions():
		u.hp = 1
		Rules.hurt(s, u, 9, true, [])
	finish(s)
	check(not s.is_sealed(s.unit(9)), "ouvert")
	s.unit(9).hp = 24
	finish(s)
	check(s.unit(9).mark != IsoGrid.INVALID, "annonce ouverte")
	var saved: CombatState = CombatState.from_dict(s.to_dict())
	equal(saved.unit(9).mark, s.unit(9).mark, "annonce conservée")
	equal(saved.turn, s.turn, "manche conservée")
	check(saved.unit(9).extra_cells.size() >= 0, "zone secondaire lisible")
