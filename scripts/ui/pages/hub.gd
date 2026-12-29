extends "res://scripts/ui/pages/feuille.gd"
## Hub : ordre des donjons, PV, bonus actifs, puis le Seuil.

signal dungeon_chosen(family: StringName)
signal enter_pressed
signal home_pressed
signal spells_chosen(first: StringName, second: StringName)

const Dungeons := preload("res://scripts/core/dungeons.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")

var _picked: Array[StringName] = []
var _inspect: StringName = &""
var _run: RunState


func show_hub(run: RunState) -> void:
	_run = run
	clear()
	dress(&"map")
	title("Hub")
	note("%d / %d PV" % [run.hp, run.hp_max()])
	if run.tree_hp > 0 or run.tree_wave > 0:
		note(_tree_text(run))
	note(_bonus_text(run))
	if run.order.is_empty():
		note("Choisis le premier donjon. L'autre suivra.")
		_spell_pick(run)
		_card(Dungeons.KILN, "Four des braises", "Cloche, Bec, Encensoir. Le feu attend.", "map/kiln.png")
		_portraits()
		_card(Dungeons.MARSH, "Marais de papier", "Crabe, Héron, Lotus. L'eau stagne.", "map/marsh.png")
	else:
		for stage: int in range(2):
			var place: StringName = run.order[stage]
			var done: bool = run.stage > stage
			var current: bool = run.stage == stage
			note("%d · %s%s" % [stage + 1, Dungeons.TITLES[place],
				" — terminé" if done else (" — à faire" if current else "")])
			_vignette(_place_art(place))
		_spell_pick(run)
		if run.stage < 2:
			button("Entrer : %s" % Dungeons.TITLES[run.place()], true).pressed.connect(_confirm_enter.bind(run))
		else:
			note("Les deux donjons sont derrière toi.")
			_vignette("map/threshold.png")
			button("Entrer : Seuil", true).pressed.connect(_confirm_enter.bind(run))
	button("Accueil").pressed.connect(home_pressed.emit)
	show()


func _card(family: StringName, name: String, detail: String, art_id: String) -> void:
	_vignette(art_id)
	note("%s\n%s" % [name, detail])
	button("Commencer par %s" % name, true).pressed.connect(_start_with.bind(family))


func _vignette(art_id: String) -> void:
	if Art.exists(art_id):
		picture(art_id, 132.0)


func _portraits() -> void:
	if not Art.exists("bestiary/bell.png"):
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	for id: String in ["bestiary/bell.png", "bestiary/bec.png", "bestiary/censer.png"]:
		if Art.exists(id):
			var face: TextureRect = Art.picture(id, 72.0)
			face.custom_minimum_size = Vector2(72, 72)
			face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			row.add_child(face)


func _place_art(place: StringName) -> String:
	match place:
		Dungeons.KILN:
			return "map/kiln.png"
		Dungeons.MARSH:
			return "map/marsh.png"
		_:
			return "map/threshold.png"


func _tree_text(run: RunState) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if run.tree_hp > 0:
		parts.append("+%d PV · arbre commun" % run.tree_hp)
	if run.tree_wave > 0:
		parts.append("+%d portée d'Onde · arbre personnel" % run.tree_wave)
	return "\n".join(parts)


func _bonus_text(run: RunState) -> String:
	if run.bonuses.is_empty():
		return "Aucun bonus pour l'instant."
	var lines: PackedStringArray = PackedStringArray()
	for b: Dictionary in run.bonuses:
		lines.append(_bonus_line(b, run))
	return "\n".join(lines)


func _spell_pick(run: RunState) -> void:
	_picked = run.spells.duplicate()
	if _inspect == &"" and not _picked.is_empty():
		_inspect = _picked[0]
	var slots: int = 3 if int(run.talent_bonus.get("s6", 0)) > 0 else 2
	note("Choisis %d sorts. Pas et une arme restent toujours là." % slots)
	note(_roles(run))
	if run.tree_wave > 0 and not &"onde" in _picked:
		note("Onde longue est inactive tant qu'Onde n'est pas équipée.")
	var grid: GridContainer = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(grid)
	for spell: StringName in RunState.SPELL_CHOICES:
		grid.add_child(_spell_tile(spell, run))
	if _inspect != &"":
		note(_spell_sheet(_inspect))
		var on: bool = _inspect in _picked
		button("Retirer %s" % CombatCommand.label(_inspect) if on else "Choisir %s" % CombatCommand.label(_inspect), true) \
			.pressed.connect(_toggle_spell.bind(_inspect, run))


func _roles(run: RunState) -> String:
	var place: StringName = run.place()
	if place == Dungeons.THRESHOLD:
		return "À venir : deux vagues, puis le Gardien."
	if place == Dungeons.MARSH:
		return "À venir : Crabe, Héron, puis Lotus."
	return "À venir : Cloche, Bec, puis Encensoir."


func _spell_tile(spell: StringName, run: RunState) -> Control:
	var cell: VBoxContainer = VBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", 2)
	var on: bool = spell in _picked
	var b: Button = InkButton.make("", InkButton.PRIMARY if on or spell == _inspect else InkButton.PLAIN, Vector2(44, 52))
	b.custom_minimum_size = Vector2(44, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(_inspect_spell.bind(spell, run))
	cell.add_child(b)
	var stamp: String = CombatCommand.stamp(spell)
	if Art.exists(stamp):
		var mark: TextureRect = Art.picture(stamp, 40.0)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.set_anchors_preset(Control.PRESET_FULL_RECT)
		mark.offset_left = 4
		mark.offset_top = 4
		mark.offset_right = -4
		mark.offset_bottom = -4
		b.add_child(mark)
	var name: Label = Fonts.label("%s%s" % [CombatCommand.label(spell), " ·" if on else ""], 11)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cell.add_child(name)
	return cell


func _inspect_spell(spell: StringName, run: RunState) -> void:
	_inspect = spell
	show_hub(run)


func _toggle_spell(spell: StringName, run: RunState) -> void:
	_inspect = spell
	if spell in _picked:
		_picked.erase(spell)
	elif _picked.size() < (3 if int(run.talent_bonus.get("s6", 0)) > 0 else 2):
		_picked.append(spell)
	else:
		_picked.remove_at(0)
		_picked.append(spell)
	var need: int = 3 if int(run.talent_bonus.get("s6", 0)) > 0 else 2
	run.spells = _picked.duplicate() if _picked.size() == need else run.spells
	show_hub(run)


func _spell_sheet(spell: StringName) -> String:
	match spell:
		&"braise":
			return "Braise · %d PA · axe %d · vue\n%d feu monocible, ou feu au sol." % [
				regles.ember_cost, regles.ember_range, regles.ember_damage]
		&"onde":
			return "Onde · %d PA · axe %d · vue\n%d eau, poussée de %d, ou flaque." % [
				regles.wave_cost, regles.wave_range, regles.wave_damage, regles.wave_push]
		&"rafale":
			return "Rafale · %d PA · axe %d · vue\nDécalage de %d, ou dissipe la vapeur." % [
				regles.gust_cost, regles.gust_range, regles.gust_push]
		&"grappin":
			return "Grappin · %d PA · axe %d–%d · vue\n%d physiques, attraction de %d." % [
				regles.hook_cost, regles.hook_min_range, regles.hook_range, regles.hook_damage, regles.hook_pull]
		&"menhir":
			return "Menhir · %d PA · axe %d–%d · vue\n%d terre, ou arbre sur une flaque libre." % [
				regles.menhir_cost, regles.menhir_min_range, regles.menhir_range, regles.menhir_damage]
		&"eboulis":
			return "Éboulis · %d PA · libre %d–%d · sans vue\nCroix : %d au centre, %d sur les bras." % [
				regles.rubble_cost, regles.rubble_min_range, regles.rubble_range, regles.rubble_damage, regles.rubble_arm]
		&"brasier":
			return "Brasier · %d PA · axe %d–%d · vue\nCarré 3×3 : %d au centre, %d autour. Brûlure." % [
				regles.blaze_cost, regles.blaze_min_range, regles.blaze_range, regles.blaze_damage, regles.blaze_side]
		&"spores":
			return "Spores · %d PA · libre %d–%d · sans vue\nCroix : poison %d pendant %d activations. Recharge %d." % [
				regles.spores_cost, regles.spores_min_range, regles.spores_range,
				regles.poison_damage, regles.poison_turns, regles.spores_cooldown]
		&"givre":
			return "Givre · %d PA · libre %d · vue\nCroix : %d froid et Gel. Recharge %d." % [
				regles.frost_cost, regles.frost_range, regles.frost_damage, regles.frost_cooldown]
		&"averse":
			return "Averse · %d PA · libre %d · sans vue\nCroix : eau au sol. Recharge %d." % [
				regles.rain_cost, regles.rain_range, regles.rain_cooldown]
	return CombatCommand.label(spell)


func _confirm_enter(run: RunState) -> void:
	if _picked.size() >= 2:
		if _picked.size() > 2:
			run.spells = _picked.duplicate()
		spells_chosen.emit(_picked[0], _picked[1])
	enter_pressed.emit()


func _start_with(family: StringName) -> void:
	if _picked.size() >= 2:
		if _picked.size() > 2 and _run != null:
			_run.spells = _picked.duplicate()
		spells_chosen.emit(_picked[0], _picked[1])
	dungeon_chosen.emit(family)


func _bonus_line(b: Dictionary, run: RunState) -> String:
	var place: String = Dungeons.TITLES.get(run.place_of(int(b["stage"])), "")
	match str(b["key"]):
		"ember_damage":
			return "+3 dégât de Braise · jusqu'à la fin du %s" % place
		"wave_range":
			return "+1 portée d'Onde · jusqu'à la fin du %s" % place
		"gust_range":
			return "+2 portée de Rafale · jusqu'à la fin du %s" % place
		"hook_damage":
			return "+3 dégât de Grappin · jusqu'à la fin du %s" % place
		"menhir_damage":
			return "+3 dégât de Menhir · jusqu'à la fin du %s" % place
		"rubble_damage":
			return "+3 dégât d'Éboulis · jusqu'à la fin du %s" % place
		"blaze_damage":
			return "+3 dégât de Brasier · jusqu'à la fin du %s" % place
		"frost_damage":
			return "+3 dégât de Givre · jusqu'à la fin du %s" % place
		"rain_range":
			return "+1 portée d'Averse · jusqu'à la fin du %s" % place
		"spores_turns":
			return "+1 activation de Spores · jusqu'à la fin du %s" % place
		"hero_hp":
			return "+6 PV maximum · jusqu'à la fin de la run"
		"staff_damage", "staff_focus":
			return "+3 au premier Bâton de chaque tour · jusqu'à la fin de la run"
		"room_shield":
			return "+3 bouclier au début de chaque salle"
	return str(b["key"])
