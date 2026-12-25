extends RefCounted
## Filtre unique entre la simulation et l'écran. Rien d'une intention n'atteint l'affichage,
## les textes ou les sons sans passer ici avec le niveau de connaissance de la famille.
## Niveau 0 : inconnu. Niveau 1 : type d'action. Niveau 2 : type, cible, trajet et chiffres.
## Deux exceptions, publiques à tout niveau : un danger déjà posé et les sceaux du Gardien.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const EnemyAction := preload("res://scripts/core/enemy_action.gd")
const Forecast := preload("res://scripts/core/forecast.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")

const TONE_NEUTRAL: StringName = &"neutre"
const TONE_THREAT: StringName = &"menace"
const TONE_MOVE: StringName = &"deplacement"
const TONE_HEAL: StringName = &"soin"


## {icon, short, long, tone, danger, aimed, from, to, target, push}. Les cases valent INVALID si masquées.
static func present(action: EnemyAction, level: int) -> Dictionary:
	var hidden: Array[Vector2i] = []
	var view: Dictionary = {
		"icon": &"inconnu", "short": "?", "long": "Intention inconnue.", "tone": TONE_NEUTRAL,
		"danger": hidden, "aimed": hidden, "from": IsoGrid.INVALID, "to": IsoGrid.INVALID,
		"target": IsoGrid.INVALID, "push": IsoGrid.INVALID,
	}
	if action.is_posed():
		view["danger"] = action.line.duplicate()
		view["long"] = "Un danger est déjà posé sur le plateau."
	if action.type == EnemyAction.SEALED:
		view["icon"] = action.type
		view["short"] = type_label(action.type)
		view["long"] = "Scellé : il n'agit pas et rien ne le blesse."
		return view
	if level <= 0:
		return view
	view["icon"] = action.type
	view["short"] = type_label(action.type)
	view["tone"] = _tone(action.type)
	view["long"] = "Prépare : %s." % type_label(action.type).to_lower()
	if level == 1:
		return view
	view["from"] = action.from
	view["to"] = action.to
	view["target"] = action.target_cell
	view["push"] = action.push_to
	view["aimed"] = action.aimed.duplicate()
	if action.is_threat():
		view["danger"] = action.line.duplicate()
	match action.type:
		EnemyAction.WAIT:
			pass
		EnemyAction.STEP:
			view["short"] = "Pas %s" % IsoGrid.cell_name(action.to)
		EnemyAction.MARK:
			view["short"] = "Marque %s" % IsoGrid.cell_name(action.target_cell)
		_:
			view["short"] = "%s %d" % [type_label(action.type), action.amount]
			if action.is_posed() and action.target_id < 0:
				view["short"] = "À vide"
	view["long"] = _long_text(action)
	return view


static func type_label(type: StringName) -> String:
	match type:
		EnemyAction.SHOT:
			return "Tir"
		EnemyAction.CHARGE:
			return "Charge"
		EnemyAction.HEAL:
			return "Soin"
		EnemyAction.STRIKE:
			return "Frappe"
		EnemyAction.STEP:
			return "Pas"
		EnemyAction.PUSH:
			return "Pousse"
		EnemyAction.MARK:
			return "Marque"
		EnemyAction.SLAM:
			return "Pique"
		EnemyAction.CROSS:
			return "Croix"
		EnemyAction.SHIELD:
			return "Bouclier"
		EnemyAction.SEALED:
			return "Scellé"
	return "Attend"


static func _tone(type: StringName) -> StringName:
	match type:
		EnemyAction.SHOT, EnemyAction.CHARGE, EnemyAction.STRIKE, EnemyAction.PUSH, \
		EnemyAction.MARK, EnemyAction.SLAM, EnemyAction.CROSS:
			return TONE_THREAT
		EnemyAction.HEAL, EnemyAction.SHIELD:
			return TONE_HEAL
		EnemyAction.STEP:
			return TONE_MOVE
	return TONE_NEUTRAL


static func _long_text(a: EnemyAction) -> String:
	var where: String = "%s en %s" % [a.target_name, IsoGrid.cell_name(a.target_cell)]
	match a.type:
		EnemyAction.SHOT:
			return "Tire sur %s : %d dégâts." % [where, a.amount]
		EnemyAction.CHARGE:
			if a.to == a.from:
				return "Percute %s : %d dégâts." % [where, a.amount]
			return "Fonce en %s sur %s : %d dégâts." % [IsoGrid.cell_name(a.to), where, a.amount]
		EnemyAction.STRIKE:
			return "Frappe %s : %d dégât%s." % [where, a.amount, "s" if a.amount > 1 else ""]
		EnemyAction.HEAL:
			return "Soigne %s : +%d PV." % [where, a.amount]
		EnemyAction.STEP:
			return "Avance de %s vers %s." % [IsoGrid.cell_name(a.from), IsoGrid.cell_name(a.to)]
		EnemyAction.PUSH:
			if a.push_to == IsoGrid.INVALID:
				return "Frappe %s contre l'obstacle : %d dégâts." % [where, a.amount]
			return "Frappe %s : %d dégâts, puis repousse en %s." % [where, a.amount, IsoGrid.cell_name(a.push_to)]
		EnemyAction.MARK:
			if a.aimed.size() > 1:
				return "Annonce une croix autour de %s, frappée au tour d'après." % IsoGrid.cell_name(a.target_cell)
			return "Marque %s, frappée au tour d'après." % IsoGrid.cell_name(a.target_cell)
		EnemyAction.SLAM:
			if a.target_id < 0:
				return "Frappe la case marquée %s : personne dessus." % IsoGrid.cell_name(a.target_cell)
			return "Frappe la case marquée %s : %d dégâts." % [IsoGrid.cell_name(a.target_cell), a.amount]
		EnemyAction.CROSS:
			var next: String = " Puis annonce la suivante autour de %s." % IsoGrid.cell_name(a.aimed[0])
			if a.target_id < 0:
				return "Frappe la croix en %s : personne dedans.%s" % [IsoGrid.cell_name(a.target_cell), next]
			return "Frappe la croix en %s : %d dégâts.%s" % [IsoGrid.cell_name(a.target_cell), a.amount, next]
		EnemyAction.SHIELD:
			return "Protège %s : bouclier %d." % [where, a.amount]
	return "Attend : aucun chemin libre."


## Vues filtrées de toutes les intentions d'une prévision, par identifiant d'unité.
static func present_all(forecast: Forecast, s: CombatState) -> Dictionary:
	var views: Dictionary = {}
	for a: EnemyAction in forecast.actions:
		views[a.unit_id] = present(a, s.knowledge_of(a.family))
	return views


## Nombre de menaces révélées par case. `only_unit` isole une unité inspectée.
static func threat_counts(views: Dictionary, only_unit: int = -1) -> Dictionary:
	var counts: Dictionary = {}
	for id: int in views:
		if only_unit >= 0 and id != only_unit:
			continue
		for cell: Vector2i in views[id]["danger"]:
			counts[cell] = int(counts.get(cell, 0)) + 1
	return counts


static func numbers_known(s: CombatState) -> bool:
	for u: UnitState in s.enemies():
		if s.knowledge_of(u.family) < 2:
			return false
	return true


## Une entrée par intention dont la partie visible change.
static func visible_changes(before: Forecast, after: Forecast, s: CombatState) -> Array[String]:
	var lines: Array[String] = []
	for a: EnemyAction in before.actions:
		var level: int = s.knowledge_of(a.family)
		var next: EnemyAction = after.action_of(a.unit_id)
		if next == null:
			continue
		var old_label: String = present(a, level)["short"]
		var new_label: String = present(next, level)["short"]
		if old_label != new_label:
			lines.append("%s : %s → %s" % [s.short_name(a.unit_id), old_label, new_label])
	return lines


## Vrai si un tir visible disparaît alors que le tireur survit. Sert au son « tir interrompu ».
static func shot_interrupted(before: Forecast, after: Forecast, s: CombatState) -> bool:
	for a: EnemyAction in before.actions:
		if a.type != EnemyAction.SHOT or s.knowledge_of(a.family) < 1:
			continue
		var next: EnemyAction = after.action_of(a.unit_id)
		if next != null and next.type != EnemyAction.SHOT:
			return true
	return false


## PV de l'héroïne après la phase ennemie, ou -1 si une intention reste masquée.
static func predicted_hero_hp(forecast: Forecast, s: CombatState) -> int:
	return forecast.state.hero().hp if numbers_known(s) else -1


## Comportement complet d'une famille, réservé au niveau 2.
static func habits(u: UnitState, level: int) -> String:
	if level < 2:
		return ""
	match u.kind:
		&"bec":
			return "Tir droit %d, portée 1–%d. Vapeur ou obstacle : il avance." % [
				regles.beak_damage, regles.beak_range]
		&"cloche":
			return "Charge %d si le passage est libre à 1–%d. Ignore la vapeur." % [
				regles.bell_damage, regles.bell_range]
		&"encensoir":
			return "Soigne %d en ligne libre à 1–%d, sinon frappe %d au contact." % [
				regles.censer_heal, regles.censer_range, regles.censer_damage]
		&"crabe":
			return "Au contact : %d et pousse d'une case, +%d si bloqué. Sinon avance." % [
				regles.crab_damage, regles.crab_wall_damage]
		&"heron":
			return "Marque ta case à 1–%d, puis la frappe pour %d au tour suivant." % [
				regles.heron_range, regles.heron_damage]
		&"lotus":
			return "Bouclier %d à un allié à 1–%d, sinon frappe %d au contact." % [
				regles.lotus_shield, regles.lotus_range, regles.lotus_damage]
		&"gardien":
			return "Ouvert : frappe la croix annoncée pour %d et annonce la suivante." % regles.guardian_damage
	return ""
