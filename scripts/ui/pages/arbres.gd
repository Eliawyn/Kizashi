extends "res://scripts/ui/pages/feuille.gd"
## Arbre permanent : cinq onglets, arbre vertical, achat, remboursement et équipement.

signal unlock_pressed(id: String)
signal refund_pressed(id: String)
signal equip_pressed(id: String, level: int)
signal reset_pressed
signal home_pressed
signal weapon_pressed(weapon: String)
signal points_adjusted(delta: int)

const MetaState := preload("res://scripts/core/meta_state.gd")
const MetaRules := preload("res://scripts/core/meta_rules.gd")
const Talents := preload("res://scripts/core/talents.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")
const TalentTree := preload("res://scripts/ui/talent_tree.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")

var _focus: String = "V1"
var _tab: String = "heros"
var _scroll: Dictionary = {}
var _last_meta: MetaState


func show_trees(meta: MetaState) -> void:
	_last_meta = meta
	if scroll != null:
		_scroll[_tab] = scroll.scroll_vertical
	clear()
	dress(&"paper")
	title("Arbres")
	_points_row(meta)
	note("Touche un nœud pour lire sa fiche. + achète, − rend le point.")
	button("Tout réinitialiser").pressed.connect(reset_pressed.emit)
	_tabs()
	note(Talents.TABS.get(_tab, _tab))
	_sheet(meta, _focus)
	var tree: TalentTree = TalentTree.new()
	tree.show_branch(meta, _tab, _focus)
	tree.picked.connect(_pick_node)
	tree.plus_pressed.connect(_plus)
	tree.minus_pressed.connect(_minus)
	column.add_child(tree)
	if _tab == "corps":
		_weapons(meta)
	note(_knowledge_text(meta))
	button("Accueil").pressed.connect(home_pressed.emit)
	show()
	if scroll != null and _scroll.has(_tab):
		scroll.scroll_vertical = int(_scroll[_tab])


func _points_row(meta: MetaState) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(row)
	var minus: Button = InkButton.make("Dev −", InkButton.PLAIN, Vector2(72, 44))
	minus.pressed.connect(points_adjusted.emit.bind(-1))
	row.add_child(minus)
	var tally: Label = Fonts.label("%d point%s" % [meta.points, "" if meta.points == 1 else "s"], 16)
	tally.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tally.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tally.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tally)
	var plus: Button = InkButton.make("Dev +", InkButton.PLAIN, Vector2(72, 44))
	plus.pressed.connect(points_adjusted.emit.bind(1))
	row.add_child(plus)


func _tabs() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(row)
	var icons: Dictionary = {
		"heros": "kizashi_e/tab_heros.png", "sorts": "kizashi_e/tab_sorts.png",
		"mobilite": "kizashi_e/tab_mobilite.png", "support": "kizashi_e/tab_support.png",
		"corps": "kizashi_e/tab_corps_a_corps.png",
	}
	for branch: String in Talents.BRANCHES:
		var caption: String = Talents.TABS[branch]
		var cell: VBoxContainer = VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 2)
		row.add_child(cell)
		var b: Button = InkButton.make("", InkButton.PRIMARY if branch == _tab else InkButton.PLAIN, Vector2(44, 44))
		b.custom_minimum_size = Vector2(44, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_pick_tab.bind(branch))
		cell.add_child(b)
		if Art.exists(str(icons[branch])):
			var mark: TextureRect = Art.picture(str(icons[branch]), 32.0)
			mark.custom_minimum_size = Vector2(32, 32)
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mark.set_anchors_preset(Control.PRESET_FULL_RECT)
			mark.offset_left = 6
			mark.offset_top = 6
			mark.offset_right = -6
			mark.offset_bottom = -6
			b.add_child(mark)
		var name: Label = Fonts.label(caption, 11)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(name)


func _pick_tab(branch: String) -> void:
	if scroll != null:
		_scroll[_tab] = scroll.scroll_vertical
	_tab = branch
	_focus = str(TalentTree.ROWS[branch][0][0])
	show_trees(_last_meta)


func _pick_node(id: String) -> void:
	_focus = id
	_scroll[_tab] = 0
	show_trees(_last_meta)


func _plus(id: String) -> void:
	_focus = id
	unlock_pressed.emit(id)


func _minus(id: String) -> void:
	_focus = id
	refund_pressed.emit(id)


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
	var links: Array[String] = Talents.missing_links(meta, id)
	var lock: String = ""
	if not links.is_empty() and Talents.acquired(meta, id) == 0:
		lock = "\nManque %s" % ", ".join(links)
	note("%s · %s\n%s\n%s · %d/%d · coût %d%s" % [
		id, data["name"], data["effect"], _state(meta, id),
		Talents.acquired(meta, id), int(data["max"]), int(data["cost"]), lock])
	if Talents.acquired(meta, id) > 0 and Talents.active_cost(id) > 0:
		var next: int = 0 if Talents.equipped(meta, id) > 0 else mini(1, Talents.acquired(meta, id))
		var eq: Button = button("Retirer %s" % data["name"] if next == 0 else "Équiper %s" % data["name"], true)
		eq.pressed.connect(equip_pressed.emit.bind(id, next))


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
