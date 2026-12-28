extends "res://scripts/ui/pages/feuille.gd"
## Arbre permanent : cinq branches, budget actif, achat et équipement.

signal unlock_pressed(id: String)
signal equip_pressed(id: String, level: int)
signal reset_pressed
signal home_pressed

const MetaState := preload("res://scripts/core/meta_state.gd")
const MetaRules := preload("res://scripts/core/meta_rules.gd")
const Talents := preload("res://scripts/core/talents.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")

var _focus: String = "V1"


func show_trees(meta: MetaState) -> void:
	clear()
	dress(&"paper")
	title("Arbres")
	note("%d point%s · budget %d / %d" % [
		meta.points, "" if meta.points == 1 else "s", Talents.budget_used(meta), meta.budget])
	note("Achat définitif. L'équipement se change entre les runs.")
	if Art.exists("mastery/tree.png"):
		picture("mastery/tree.png", 120.0)
	for branch: String in Talents.BRANCHES:
		note(_branch_title(branch))
		for id: String in Talents.IDS:
			if str(Talents.node(id).get("branch", "")) == branch:
				_node(meta, id)
	_sheet(meta, _focus)
	button("Remise à zéro de la sélection").pressed.connect(reset_pressed.emit)
	note(_knowledge_text(meta))
	button("Accueil").pressed.connect(home_pressed.emit)
	show()


func _branch_title(branch: String) -> String:
	return {
		"vitalite": "Vitalité · Vert", "puissance": "Puissance · Vermillon",
		"mobilite": "Mobilité · Turquoise", "impact": "Impact · Bleu",
		"sorts": "Maîtrise des sorts · Violet",
	}.get(branch, branch)


func _node(meta: MetaState, id: String) -> void:
	var data: Dictionary = Talents.node(id)
	var stamp: String = str(data.get("icon", ""))
	if stamp != "" and Art.exists(stamp):
		picture(stamp, 48.0)
	var state: String = _state(meta, id)
	note("%s · %s\n%s\n%s · %d/%d · coût %d" % [
		id, data["name"], data["effect"], state,
		Talents.acquired(meta, id), int(data["max"]), int(data["cost"])])
	var buy: Button = button("Acheter %s" % data["name"], Talents.can_buy(meta, id))
	buy.pressed.connect(unlock_pressed.emit.bind(id))
	var next: int = 0 if Talents.equipped(meta, id) > 0 else mini(1, Talents.acquired(meta, id))
	if Talents.acquired(meta, id) > 0:
		var eq: Button = button("Équiper %s" % data["name"] if next > 0 else "Retirer %s" % data["name"], true)
		eq.pressed.connect(equip_pressed.emit.bind(id, next if next > 0 else 0))
	_focus = id if _focus == "" else _focus


func _state(meta: MetaState, id: String) -> String:
	if Talents.equipped(meta, id) > 0:
		return "équipé"
	if Talents.acquired(meta, id) > 0:
		return "débloqué"
	if Talents.can_buy(meta, id):
		return "achetable"
	return "verrouillé"


func _sheet(meta: MetaState, id: String) -> void:
	var data: Dictionary = Talents.node(id)
	if data.is_empty():
		return
	note("Fiche · %s\nAvant : %d  Après : %d\n%s" % [
		data["name"], Talents.acquired(meta, id),
		mini(int(data["max"]), Talents.acquired(meta, id) + 1), data["effect"]])


func _knowledge_text(meta: MetaState) -> String:
	var lines: PackedStringArray = PackedStringArray(["Connaissance"])
	var titles: Dictionary = {"four": "Four", "marais": "Marais", "seuil": "Seuil"}
	for family: StringName in MetaState.FAMILIES:
		var level: int = MetaRules.knowledge_for(meta, family, null)
		var label: String = ["inconnue", "type d'action", "intention complète"][level]
		var wins: int = meta.family_wins(family)
		lines.append("%s · %s · %d victoire%s" % [
			titles[String(family)], label, wins, "" if wins == 1 else "s"])
	return "\n".join(lines)
