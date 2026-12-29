extends "res://tests/suite_base.gd"

const Dungeons := preload("res://scripts/core/dungeons.gd")


func _seuil(first_marsh: bool = false) -> CombatState:
	var order: Array[StringName] = [Dungeons.KILN, Dungeons.MARSH]
	if first_marsh:
		order = [Dungeons.MARSH, Dungeons.KILN]
	return Dungeons.build(Dungeons.THRESHOLD, 0, order, 1, 2)


func _kill_wave(s: CombatState) -> void:
	var events: Array[Dictionary] = []
	for u: UnitState in s.minions():
		u.hp = 1
		Rules.hurt(s, u, 9, true, events)


func test_sceaux_et_invulnerabilite() -> void:
	var s: CombatState = _seuil()
	check(s.is_sealed(s.unit(9)), "scellé au départ")
	equal(s.seals_left(), 2, "deux sceaux")
	equal(s.current_wave(), 1, "vague 1")
	var events: Array[Dictionary] = []
	Rules.hurt(s, s.unit(9), 4, false, events)
	equal(s.unit(9).hp, 48, "aucun dégât")
	check(Intent.present(Planner.forecast(s).action_of(9), 0)["short"] in ["Scellé", "?"], "sceau visible au niveau 0")
	equal(reason(s, CombatCommand.STAFF, "D1"), "Le bâton frappe une case adjacente.", "hors de portée, pas le sceau")
	s.hero().cell = at("D2")
	check(reason(s, &"braise", "D1").contains("scellé"), "sort refusé tant qu'il est scellé")


func test_vagues_dans_les_deux_ordres() -> void:
	for marsh_first: bool in [false, true]:
		var s: CombatState = _seuil(marsh_first)
		equal(s.unit(1).kind, &"crabe" if marsh_first else &"cloche", "combattant de la première famille")
		equal(s.unit(2).kind, &"heron" if marsh_first else &"bec", "tireur de la première famille")
		_kill_wave(s)
		equal(s.seals_left(), 1, "un sceau reste")
		check(s.is_sealed(s.unit(9)), "encore scellé")
		finish(s)
		equal(s.unit(3).kind, &"cloche" if marsh_first else &"crabe", "seconde vague")
		equal(s.current_wave(), 2, "vague 2")
		_kill_wave(s)
		equal(s.seals_left(), 0, "gardien ouvert")
		check(not s.is_sealed(s.unit(9)), "plus scellé")


func test_croix_annoncee_puis_frappee() -> void:
	var s: CombatState = _seuil()
	_kill_wave(s)
	finish(s)
	_kill_wave(s)
	equal(finish(s)[0].type, EnemyAction.CROSS, "zone scellée déjà annoncée")
	equal(s.unit(9).mark, s.hero().cell, "annonce ouverte suivante")
	var view: Dictionary = Intent.present(Planner.forecast(s).action_of(9), 0)
	check(view["danger"].has(s.hero().cell) or not view["danger"].is_empty(), "zone posée visible au niveau 0")
	var hp: int = s.hero().hp
	var strike: StringName = finish(s)[0].type
	check(strike in [EnemyAction.CROSS, EnemyAction.RING, EnemyAction.FISSURE], "frappe la zone ouverte")
	check(s.hero().hp < hp, "dégâts de la zone ouverte")
	s.hero().cell = at("A9")
	hp = s.hero().hp
	finish(s)
	equal(s.hero().hp, hp, "hors de la zone, aucun dégât")


func test_vague_arrive_apres_la_phase() -> void:
	var s: CombatState = _seuil()
	_kill_wave(s)
	check(s.unit(3) == null, "pas encore entrée")
	finish(s)
	check(s.unit(3) != null and s.unit(4) != null, "vague entrée en fin de phase")
	equal(s.turn, 2, "le joueur la voit avant qu'elle agisse")


func test_recit_de_la_vague() -> void:
	var Text := preload("res://scripts/ui/combat_text.gd")
	var s: CombatState = _seuil()
	_kill_wave(s)
	var before: CombatState = s.clone()
	var actions: Array[EnemyAction] = []
	var events: Array[Dictionary] = []
	Planner.play_enemy_phase(s, actions, events)
	var story: String = Text.recap(events, before)
	check(story.contains("Une vague arrive"), "le récit nomme la vague sans chercher une unité absente")
	equal(before.short_name(3), "", "une unité absente n'a pas de nom")
