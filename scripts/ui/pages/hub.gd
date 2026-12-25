extends "res://scripts/ui/pages/feuille.gd"
## Hub : ordre des donjons, PV, bonus actifs, puis le Seuil.

signal dungeon_chosen(family: StringName)
signal enter_pressed
signal home_pressed

const Dungeons := preload("res://scripts/core/dungeons.gd")
const RunState := preload("res://scripts/core/run_state.gd")


func show_hub(run: RunState) -> void:
	clear()
	dress(&"map")
	title("Hub")
	note("%d / %d PV" % [run.hp, run.hp_max()])
	if run.tree_hp > 0 or run.tree_wave > 0:
		note(_tree_text(run))
	note(_bonus_text(run))
	if run.order.is_empty():
		note("Choisis le premier donjon. L'autre suivra.")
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
		if run.stage < 2:
			button("Entrer : %s" % Dungeons.TITLES[run.place()], true).pressed.connect(enter_pressed.emit)
		else:
			note("Les deux donjons sont derrière toi.")
			_vignette("map/threshold.png")
			button("Entrer : Seuil", true).pressed.connect(enter_pressed.emit)
	button("Accueil").pressed.connect(home_pressed.emit)
	show()


func _card(family: StringName, name: String, detail: String, art_id: String) -> void:
	_vignette(art_id)
	note("%s\n%s" % [name, detail])
	button("Commencer par %s" % name, true).pressed.connect(dungeon_chosen.emit.bind(family))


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


func _bonus_line(b: Dictionary, run: RunState) -> String:
	var place: String = Dungeons.TITLES.get(run.place_of(int(b["stage"])), "")
	match str(b["key"]):
		"ember_damage":
			return "+1 dégât de Braise · jusqu'à la fin du %s" % place
		"wave_range":
			return "+1 portée d'Onde · jusqu'à la fin du %s" % place
		"hero_hp":
			return "+2 PV maximum · jusqu'à la fin de la run"
		"staff_damage":
			return "+1 dégât de bâton · jusqu'à la fin de la run"
	return str(b["key"])
