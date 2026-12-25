extends "res://scripts/ui/pages/feuille.gd"
## Arbres commun et personnel. Un nœud chacun, ceux de la spécification.

signal unlock_pressed(id: String)
signal home_pressed

const MetaState := preload("res://scripts/core/meta_state.gd")
const MetaRules := preload("res://scripts/core/meta_rules.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")


func show_trees(meta: MetaState) -> void:
	clear()
	dress(&"paper")
	title("Arbres")
	var plural: String = "" if meta.points == 1 else "s"
	note("%d point%s disponible%s" % [meta.points, plural, plural])
	note("Un nœud débloqué vaut pour la prochaine run.")
	if Art.exists("mastery/tree.png"):
		picture("mastery/tree.png", 180.0)
	if Art.exists("home/traveler.png"):
		picture("home/traveler.png", 96.0)
	_node(meta, MetaState.NODE_COMMON, "Commun · Souffle",
		"+%d PV maximum" % regles.node_hero_hp, "")
	_node(meta, MetaState.NODE_PERSONAL, "Personnel · Onde longue",
		"+%d portée d'Onde" % regles.node_wave_range, "shared/spell_onde.png")
	note(_knowledge_text(meta))
	button("Accueil").pressed.connect(home_pressed.emit)
	show()


func _node(meta: MetaState, id: String, name: String, detail: String, stamp: String) -> void:
	if stamp != "" and Art.exists(stamp):
		picture(stamp, 72.0)
	note("%s\n%s" % [name, detail])
	if meta.has_node(id):
		note("Débloqué.")
		return
	var cost: int = MetaRules.node_cost(id)
	var caption: String = "Débloquer %s · %d point" % [name.split(" · ")[-1], cost]
	var b: Button = button(caption, meta.points >= cost)
	if meta.points < cost:
		note("Il faut %d point. Termine un donjon, puis lis le bilan." % cost)
	b.pressed.connect(unlock_pressed.emit.bind(id))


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
