extends "res://scripts/ui/pages/feuille.gd"
## Arbre permanent : cinq onglets, budget actif, achat et équipement.

signal unlock_pressed(id: String)
signal equip_pressed(id: String, level: int)
signal reset_pressed
signal home_pressed
signal weapon_pressed(weapon: String)

const MetaState := preload("res://scripts/core/meta_state.gd")
const MetaRules := preload("res://scripts/core/meta_rules.gd")
const Talents := preload("res://scripts/core/talents.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")

var _focus: String = "V1"
var _tab: String = "heros"
var _family: String = ""
var _scroll: Dictionary = {}


func show_trees(meta: MetaState) -> void:
	_last_meta = meta
	if scroll != null:
		_scroll[_tab] = scroll.scroll_vertical
	clear()
	dress(&"paper")
	title("Arbres")
	note("%d point%s · budget %d / %d" % [
		meta.points, "" if meta.points == 1 else "s", Talents.budget_used(meta), meta.budget])
	note("Achat définitif. L'équipement se change entre les runs.")
	_tabs()
	note(Talents.TABS.get(_tab, _tab))
	if _tab == "sorts":
		_filters()
	var ranks: Dictionary = {}
	for id: String in Talents.IDS:
		var data: Dictionary = Talents.node(id)
		if str(data.get("branch", "")) != _tab:
			continue
		if _tab == "sorts" and _family != "" and not _in_family(id, _family):
			continue
		var rank: int = Talents.rank_of(id)
		if not ranks.has(rank):
			ranks[rank] = []
		ranks[rank].append(id)
	var keys: Array = ranks.keys()
	keys.sort()
	for rank: Variant in keys:
		note("Rang %d" % int(rank))
		for id: String in ranks[rank]:
			_node(meta, id)
	_sheet(meta, _focus)
	if _tab == "corps":
		_weapons(meta)
	button("Remise à zéro de la sélection").pressed.connect(reset_pressed.emit)
	note(_knowledge_text(meta))
	button("Accueil").pressed.connect(home_pressed.emit)
	show()
	if scroll != null and _scroll.has(_tab):
		scroll.scroll_vertical = int(_scroll[_tab])


func _tabs() -> void:
	var bar: ScrollContainer = ScrollContainer.new()
	bar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	bar.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bar.custom_minimum_size = Vector2(0, 52)
	column.add_child(bar)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bar.add_child(row)
	var icons: Dictionary = {
		"heros": "kizashi_e/tab_heros.png", "sorts": "kizashi_e/tab_sorts.png",
		"mobilite": "kizashi_e/tab_mobilite.png", "support": "kizashi_e/tab_support.png",
		"corps": "kizashi_e/tab_corps_a_corps.png",
	}
	for branch: String in Talents.BRANCHES:
		var caption: String = Talents.TABS[branch]
		var b: Button = InkButton.make(caption, InkButton.PRIMARY if branch == _tab else InkButton.PLAIN, Vector2(44, 44))
		b.custom_minimum_size = Vector2(44, 44)
		b.pressed.connect(_pick_tab.bind(branch))
		row.add_child(b)
		if Art.exists(str(icons[branch])):
			var mark: TextureRect = Art.picture(str(icons[branch]), 28.0)
			mark.custom_minimum_size = Vector2(28, 28)
			row.add_child(mark)


func _filters() -> void:
	note("Filtre de famille")
	for family: String in ["", "onde", "feu", "terre", "froid"]:
		var caption: String = "Tous" if family == "" else family.capitalize()
		var b: Button = button(caption, _family == family)
		b.pressed.connect(_pick_family.bind(family))


func _in_family(id: String, family: String) -> bool:
	match family:
		"onde":
			return id in ["I1", "I2", "I3", "I4", "I5", "I6"]
		"feu":
			return id in ["P2", "S1", "S5"]
		"terre":
			return id in ["T1", "T2", "T3"]
		"froid":
			return id in ["T4"]
	return true


func _pick_tab(branch: String) -> void:
	if scroll != null:
		_scroll[_tab] = scroll.scroll_vertical
	_tab = branch
	_family = ""
	show_trees(_last_meta)


func _pick_family(family: String) -> void:
	if scroll != null:
		_scroll[_tab] = scroll.scroll_vertical
	_family = family
	show_trees(_last_meta)


var _last_meta: MetaState


func _node(meta: MetaState, id: String) -> void:
	_last_meta = meta
	var data: Dictionary = Talents.node(id)
	var stamp: String = str(data.get("icon", ""))
	if stamp != "" and Art.exists(stamp):
		picture(stamp, 48.0)
	var state: String = _state(meta, id)
	var links: Array[String] = Talents.missing_links(meta, id)
	var lock: String = ""
	if not links.is_empty() and Talents.acquired(meta, id) == 0:
		lock = " · manque %s" % ", ".join(links)
	note("%s · %s\n%s\n%s · %d/%d · coût %d%s" % [
		id, data["name"], data["effect"], state,
		Talents.acquired(meta, id), int(data["max"]), int(data["cost"]), lock])
	var buy: Button = button("Acheter %s" % data["name"], Talents.can_buy(meta, id))
	buy.custom_minimum_size = Vector2(44, 44)
	buy.pressed.connect(unlock_pressed.emit.bind(id))
	var next: int = 0 if Talents.equipped(meta, id) > 0 else mini(1, Talents.acquired(meta, id))
	if Talents.acquired(meta, id) > 0 and Talents.active_cost(id) > 0:
		var eq: Button = button("Équiper %s" % data["name"] if next > 0 else "Retirer %s" % data["name"], true)
		eq.pressed.connect(equip_pressed.emit.bind(id, next if next > 0 else 0))
	_focus = id if _focus == "" else _focus


func _weapons(meta: MetaState) -> void:
	note("Arme équipée : %s" % CombatCommand.label(Talents.selected_weapon(meta)))
	for pair: Array in [["baton", "W0"], ["katana", "W1"], ["naginata", "W2"], ["maillet", "W3"]]:
		var weapon: String = pair[0]
		var license: String = pair[1]
		var open: bool = Talents.acquired(meta, license) > 0
		var b: Button = button("Choisir %s" % CombatCommand.label(StringName(weapon)), open)
		b.pressed.connect(weapon_pressed.emit.bind(weapon))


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
