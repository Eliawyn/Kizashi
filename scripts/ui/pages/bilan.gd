extends "res://scripts/ui/pages/feuille.gd"
## Bilan : issue, combats, points crédités une fois, succès, connaissance et mesures.

signal home_pressed
signal trees_pressed

const RunState := preload("res://scripts/core/run_state.gd")
const Dungeons := preload("res://scripts/core/dungeons.gd")
const MetaState := preload("res://scripts/core/meta_state.gd")
const MetaRules := preload("res://scripts/core/meta_rules.gd")


func show_report(run: RunState, meta: MetaState, fresh: Array[String]) -> void:
	clear()
	dress(&"paper")
	title("Victoire" if run.is_won() else "Défaite")
	if run.is_won():
		_victory_art()
	if run.order.size() == 2:
		note("%s, puis %s, puis le Seuil." % [Dungeons.TITLES[run.order[0]], Dungeons.TITLES[run.order[1]]])
	for r: Dictionary in run.results:
		var place: StringName = run.place_of(int(r["stage"]))
		var room: int = int(r["room"]) + 1
		var outcome: String = "vaincu" if r["won"] else "tombée"
		note("%s · salle %d · tour %d · %d PV · %s" % [
			Dungeons.TITLES.get(place, "Salle"), room, r["turns"], r["hp"], outcome])
	note("%d tours en tout." % run.total_turns())
	if run.bonuses.is_empty():
		note("Aucun bonus pris.")
	else:
		for b: Dictionary in run.bonuses:
			note(_bonus_name(str(b["key"])))
	var gained: int = run.points_gained
	note("%d point%s crédité%s · %d disponible%s" % [
		gained, "" if gained == 1 else "s", "" if gained == 1 else "s",
		meta.points, "" if meta.points == 1 else "s"])
	if fresh.is_empty():
		note("Aucun nouveau succès.")
	else:
		for id: String in fresh:
			note(MetaRules.achievement_label(id))
	note(_measures(run))
	if meta.points > 0:
		button("Arbres", true).pressed.connect(trees_pressed.emit)
	button("Accueil", meta.points <= 0).pressed.connect(home_pressed.emit)
	show()


func _victory_art() -> void:
	if Art.exists("victory/island.png"):
		picture("victory/island.png", 150.0)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size = Vector2(0, 88)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	for id: String in ["home/traveler.png", "victory/broken_bec.png", "victory/ember.png"]:
		if Art.exists(id):
			var piece: TextureRect = Art.picture(id, 88.0)
			piece.custom_minimum_size = Vector2(80, 88)
			piece.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(piece)


func _measures(run: RunState) -> String:
	return "Mesures · %d tours · %d dégâts reçus · %d intentions modifiées · Braise %d · Onde %d" % [
		int(run.measures.get("turns", 0)), int(run.measures.get("damage", 0)),
		int(run.measures.get("intents", 0)), int(run.measures.get("braise", 0)),
		int(run.measures.get("onde", 0))]


func _bonus_name(key: String) -> String:
	match key:
		"ember_damage":
			return "+1 dégât de Braise"
		"wave_range":
			return "+1 portée d'Onde"
		"hero_hp":
			return "+2 PV maximum"
		"staff_damage":
			return "+1 dégât de bâton"
	return key
