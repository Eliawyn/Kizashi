extends "res://scripts/ui/pages/feuille.gd"
## Accueil : nouvelle run, reprises séparées, arbres, comparaison des intentions, tests.

signal new_run
signal resume_run
signal resume_training
signal learning
signal tests
signal trees
signal intents_toggled

const MetaState := preload("res://scripts/core/meta_state.gd")


func show_home(has_run: bool, run_label: String, has_training: bool, meta: MetaState) -> void:
	clear()
	dress(&"home")
	if Art.exists("home/logo.png"):
		picture("home/logo.png", 72.0)
		var hidden: Label = Fonts.label("Kizashi", 28, true)
		hidden.visible = false
		column.add_child(hidden)
	else:
		title("Kizashi")
	_stage()
	note("Deux donjons, un seuil. Prévoir le tour adverse, puis en tirer parti.")
	note("%d point%s · %d nœud%s" % [
		meta.points, "" if meta.points == 1 else "s",
		meta.nodes.size(), "" if meta.nodes.size() == 1 else "s"])
	if has_run:
		button("Reprendre la run", true).pressed.connect(resume_run.emit)
		note(run_label)
		button("Nouvelle run").pressed.connect(new_run.emit)
	else:
		button("Nouvelle run", true).pressed.connect(new_run.emit)
	button("Arbres").pressed.connect(trees.emit)
	var compare: String = "Intentions visibles dès le début" if meta.full_intents \
		else "Intentions selon la connaissance"
	button(compare).pressed.connect(intents_toggled.emit)
	note("La comparaison s'applique à la prochaine salle. Le mode test ignore les prérequis.")
	if has_training:
		button("Reprendre l'entraînement").pressed.connect(resume_training.emit)
	button("Apprentissage guidé").pressed.connect(learning.emit)
	button("Combats de test").pressed.connect(tests.emit)
	show()


func _stage() -> void:
	if not Art.exists("home/torii_steps.png") and not Art.exists("home/traveler.png"):
		return
	var stage: Control = Control.new()
	stage.custom_minimum_size = Vector2(0, 210)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(stage)
	if Art.exists("home/torii_steps.png"):
		var torii: TextureRect = Art.picture("home/torii_steps.png")
		torii.set_anchors_preset(Control.PRESET_FULL_RECT)
		stage.add_child(torii)
	if Art.exists("home/traveler.png"):
		var traveler: TextureRect = Art.picture("home/traveler.png")
		traveler.anchor_left = 0.28
		traveler.anchor_right = 0.70
		traveler.anchor_top = 0.22
		traveler.anchor_bottom = 0.96
		traveler.offset_left = 0.0
		traveler.offset_right = 0.0
		traveler.offset_top = 0.0
		traveler.offset_bottom = 0.0
		stage.add_child(traveler)
