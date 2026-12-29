extends Node
## Contrôleur : relie saisie, session, plateau, HUD et son. Ne contient aucune règle de combat.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")
const Rules := preload("res://scripts/core/combat_rules.gd")
const Forecast := preload("res://scripts/core/forecast.gd")
const Intent := preload("res://scripts/core/intent_presenter.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const Scenarios := preload("res://scripts/core/scenarios.gd")
const Session := preload("res://scripts/game/combat_session.gd")
const SaveStore := preload("res://scripts/game/save_store.gd")
const Preview := preload("res://scripts/game/preview.gd")
const Settings := preload("res://scripts/game/settings.gd")
const Synth := preload("res://scripts/audio/synth.gd")
const BoardView := preload("res://scripts/view/board_view.gd")
const LabelLayer := preload("res://scripts/view/label_layer.gd")
const Loupe := preload("res://scripts/view/loupe.gd")
const Actor := preload("res://scripts/view/actor.gd")
const Baked := preload("res://scripts/view/baked.gd")
const Decor := preload("res://scripts/view/painters/decor.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const TestMenu := preload("res://scripts/ui/test_menu.gd")
const Notice := preload("res://scripts/ui/notice.gd")
const BoardInput := preload("res://scripts/ui/board_input.gd")
const Text := preload("res://scripts/ui/combat_text.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Dungeons := preload("res://scripts/core/dungeons.gd")
const RunRules := preload("res://scripts/core/run_rules.gd")
const Accueil := preload("res://scripts/ui/pages/accueil.gd")
const Hub := preload("res://scripts/ui/pages/hub.gd")
const BonusPage := preload("res://scripts/ui/pages/bonus.gd")
const Bilan := preload("res://scripts/ui/pages/bilan.gd")
const Arbres := preload("res://scripts/ui/pages/arbres.gd")
const MetaState := preload("res://scripts/core/meta_state.gd")

const NO_UNIT: int = -1
## Garde après une résolution : un double clic ne termine jamais deux tours.
const SETTLE_TIME: float = 0.35

## Dossier des sauvegardes. Les tests et l'option « -- --dossier= » l'isolent.
var data_folder: String = "user://"
## Marges sûres imposées (gauche, haut, droite, bas) en unités logiques ; négatif = automatique.
var forced_insets: Vector4 = Vector4(-1, -1, -1, -1)

var session: Session
var settings: Settings
var audio: Synth
var board: BoardView
var labels: LabelLayer
var input: BoardInput
var hud: Hud
var menu: TestMenu
var notice: Notice
var loupe: Loupe
var home: Accueil
var hub: Hub
var bonus_page: BonusPage
var report: Bilan
var trees: Arbres

var skill: StringName = &""
var gust_target: Vector2i = Vector2i(-1, -1)
var preview: Preview
var inspected: int = NO_UNIT
var locked: bool = false
var board_transform: Transform2D = Transform2D.IDENTITY

var _decor: Baked
var _entry: Dictionary = {}
var _area: Vector2 = Vector2.ZERO
var _insets: Vector4 = Vector4.ZERO
var _board_area: Rect2 = Rect2()
var _pixel_ratio: float = 1.0
var _motif: StringName = &"four"
var _notice_first: Callable
var _notice_second: Callable


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--dossier="):
			data_folder = "user://".path_join(arg.trim_prefix("--dossier="))
	session = Session.new(SaveStore.new(data_folder))
	settings = Settings.new(data_folder)
	_build()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_open_session()


func _build() -> void:
	_decor = Baked.new(Decor.new())
	add_child(_decor)
	board = BoardView.new()
	board.reduced_motion = settings.reduced_motion
	add_child(board)
	labels = LabelLayer.new()
	add_child(labels)
	input = BoardInput.new()
	add_child(input)
	var front: CanvasLayer = CanvasLayer.new()
	front.layer = 1
	add_child(front)
	hud = Hud.new()
	front.add_child(hud)
	loupe = Loupe.new()
	front.add_child(loupe)
	home = Accueil.new()
	hub = Hub.new()
	bonus_page = BonusPage.new()
	report = Bilan.new()
	trees = Arbres.new()
	for page: Control in [home, hub, bonus_page, report, trees]:
		page.hide()
		front.add_child(page)
	notice = Notice.new()
	notice.hide()
	front.add_child(notice)
	menu = TestMenu.new()
	menu.setup(settings)
	menu.hide()
	front.add_child(menu)
	audio = Synth.new()
	add_child(audio)
	audio.setup(settings)

	board.sound_requested.connect(func(key: StringName) -> void: audio.play(key))
	board.actors_moved.connect(_refresh_labels)
	input.touched.connect(_on_touch)
	input.dragged.connect(_on_drag)
	input.held.connect(_on_hold)
	input.released.connect(_on_release)
	hud.skill_pressed.connect(_on_skill)
	hud.cancel_pressed.connect(cancel)
	hud.confirm_pressed.connect(confirm)
	hud.end_pressed.connect(end_turn)
	hud.restart_pressed.connect(restart)
	hud.menu_pressed.connect(open_menu)
	hud.skip_guide_pressed.connect(_on_skip_guide)
	notice.primary.pressed.connect(func() -> void: _notice_first.call())
	notice.secondary.pressed.connect(func() -> void: _notice_second.call())
	menu.closed.connect(close_menu)
	menu.scenario_chosen.connect(func(id: StringName) -> void:
		_launch(id, session.state.ap_max if session.state != null else 0))
	menu.ap_chosen.connect(func(ap: int) -> void:
		if session.state != null and not session.in_run:
			_launch(session.state.scenario, ap))
	menu.knowledge_chosen.connect(_on_knowledge)
	menu.guide_requested.connect(func() -> void:
		session.reset_guide()
		_launch(Scenarios.LEARNING, session.state.ap_max if session.state != null else 0))
	menu.settings_changed.connect(_on_settings)
	menu.motif_chosen.connect(func(motif: StringName) -> void:
		_motif = motif
		audio.set_motif(motif)
		_refresh_menu())
	menu.home_requested.connect(_go_home)
	menu.talents_requested.connect(_on_test_talents)
	menu.replay_requested.connect(_on_replay_spawn)
	menu.reroll_requested.connect(_on_reroll_spawn)
	menu.historical_requested.connect(_on_historical_spawn)
	home.new_run.connect(_on_new_run)
	home.resume_run.connect(_on_resume_run)
	home.resume_training.connect(_on_resume_training)
	home.learning.connect(func() -> void:
		session.reset_guide()
		_launch(Scenarios.LEARNING, 0))
	home.tests.connect(func() -> void:
		_hide_pages()
		open_menu())
	hub.dungeon_chosen.connect(_on_dungeon)
	hub.enter_pressed.connect(_on_enter_stage)
	hub.spells_chosen.connect(_on_spells)
	hub.home_pressed.connect(_go_home)
	bonus_page.chosen.connect(_on_bonus)
	report.home_pressed.connect(_go_home)
	report.trees_pressed.connect(_show_trees)
	home.trees.connect(_show_trees)
	home.intents_toggled.connect(_on_intents)
	trees.home_pressed.connect(_go_home)
	trees.unlock_pressed.connect(_on_unlock)
	trees.refund_pressed.connect(_on_refund)
	trees.equip_pressed.connect(_on_equip)
	trees.reset_pressed.connect(_on_reset_talents)
	trees.weapon_pressed.connect(_on_weapon)
	trees.points_adjusted.connect(_on_points_adjusted)


func _open_session() -> void:
	var status: StringName = session.resume()
	_show_home()
	if status == SaveStore.BROKEN:
		_show_notice("Sauvegarde illisible", "La sauvegarde et sa copie de secours sont abîmées. L'accueil est prêt.",
			Palette.RED, "Continuer", _close_notice, "", _close_notice)


# --- Mise en page --------------------------------------------------------------------------------

## Unités logiques = pixels jusqu'à 430 × 700, puis agrandissement uniforme de tout l'écran.
static func scale_for(pixels: Vector2) -> float:
	return maxf(1.0, minf(pixels.x / 430.0, pixels.y / 700.0))


func _layout() -> void:
	var window: Window = get_window()
	var pixels: Vector2 = Vector2(window.size)
	# Au lancement, certains téléphones annoncent encore une fenêtre vide.
	if pixels.x < 2.0 or pixels.y < 2.0:
		return
	var ratio: float = scale_for(pixels)
	if not is_equal_approx(window.content_scale_factor, ratio):
		window.content_scale_factor = ratio
	_pixel_ratio = ratio
	_area = pixels / ratio
	_insets = _safe_insets(pixels, ratio)
	_board_area = hud.arrange(_area, _insets, ratio)
	board_transform = IsoGrid.fit(_board_area)
	board.place(board_transform, ratio)
	menu.arrange(_area, _insets)
	for page: Control in [home, hub, bonus_page, report, trees]:
		page.arrange(_area, _insets)
	var decor: Decor = _decor.painter as Decor
	decor.arrange(_area, board_transform, _insets.y, _board_area.position.y, Hud.is_compact(_area))
	_decor.bake(ratio)
	input.cancel_hold()
	loupe.close()
	if session != null and session.state != null:
		refresh()


func _safe_insets(pixels: Vector2, ratio: float) -> Vector4:
	if forced_insets.x >= 0.0:
		return forced_insets
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
	# Une zone sûre vide ou plus grande que la fenêtre donnerait des marges absurdes.
	if safe.size.x < 2.0 or safe.size.y < 2.0:
		return Vector4.ZERO
	return Vector4(
		clampf(safe.position.x, 0.0, pixels.x),
		clampf(safe.position.y, 0.0, pixels.y),
		clampf(pixels.x - safe.end.x, 0.0, pixels.x),
		clampf(pixels.y - safe.end.y, 0.0, pixels.y)) / ratio


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			_save_now()
			get_tree().quit()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_on_back()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_save_now()
		NOTIFICATION_APPLICATION_RESUMED:
			# Certains téléphones perdent les textures calculées en arrière-plan.
			if board != null:
				board.rebake()
				_layout()


func _save_now() -> void:
	if session != null:
		session.save()


func _on_back() -> void:
	if menu.visible:
		close_menu()
	elif notice.visible:
		_close_notice()
	elif skill != &"":
		cancel()
	elif home.visible:
		_save_now()
		get_tree().quit()
	else:
		_go_home()


# --- Saisie --------------------------------------------------------------------------------------

func _on_touch(point: Vector2) -> void:
	if locked or session.state == null or session.state.is_over() or _page_open():
		return
	if skill != &"":
		_aim(IsoGrid.screen_to_cell(board_transform, point))


func _on_drag(point: Vector2) -> void:
	if not locked and skill != &"":
		_aim(IsoGrid.screen_to_cell(board_transform, point))


func _on_hold(point: Vector2) -> void:
	if locked:
		return
	var cell: Vector2i = IsoGrid.screen_to_cell(board_transform, point)
	loupe.open(point, IsoGrid.cell_name(cell) if cell != IsoGrid.INVALID else "", _pixel_ratio, _insets.y + 4.0)


func _on_release(point: Vector2, _was_held: bool) -> void:
	loupe.close()
	if locked or skill != &"" or session.state == null or session.state.is_over() or _page_open():
		return
	inspect_at(point)


## Hors ciblage : la silhouette d'abord, sinon la dalle.
func inspect_at(point: Vector2) -> void:
	var local: Vector2 = board_transform.affine_inverse() * point
	var id: int = board.unit_under(local)
	var cell: Vector2i = IsoGrid.local_to_cell(local)
	if id == NO_UNIT and cell != IsoGrid.INVALID and session.state.unit_at(cell) != null:
		id = session.state.unit_at(cell).id
	if id != NO_UNIT:
		inspected = NO_UNIT if id == inspected else id
		if inspected == NO_UNIT:
			_default_entry()
		else:
			_entry = Text.inspect(session.state, id, session.forecast())
	elif cell != IsoGrid.INVALID:
		inspected = NO_UNIT
		_entry = Text.tile(session.state, cell)
	else:
		inspected = NO_UNIT
		_default_entry()
	refresh()


func _on_skill(chosen: StringName) -> void:
	if locked or session.state.is_over():
		return
	if skill == chosen:
		cancel()
		return
	_reset_selection()
	var reason: String = Rules.skill_block_reason(session.state, chosen)
	if chosen == CombatCommand.MOVE and session.move_locked():
		reason = "Le guide compare d'abord Onde et Braise. « Passer » le libère tout de suite."
	if reason != "" and not (reason.contains("coûte") and chosen in CombatCommand.SPELLS):
		_entry = Text.unavailable(chosen, reason)
		if reason.contains("PA"):
			skill = chosen
			_entry = Text.choose(chosen, Rules.range_cells(session.state, chosen).size())
	else:
		skill = chosen
		_entry = Text.choose(chosen, Rules.range_cells(session.state, chosen).size())
	refresh()


## Prévisualise la compétence choisie sur une case. Un point hors plateau ne change rien.
func _aim(cell: Vector2i) -> void:
	if cell == IsoGrid.INVALID:
		return
	if skill == CombatCommand.GUST and gust_target != IsoGrid.INVALID:
		var dest: Vector2i = cell
		if not IsoGrid.in_grid(cell) or cell == gust_target:
			for side: Vector2i in Rules.gust_destinations(session.state, gust_target, session.state.hero().cell):
				if not IsoGrid.in_grid(side):
					dest = side
					break
		preview = session.preview(skill, gust_target, dest)
		if preview.ok:
			_entry = Text.preview(session.state, preview)
		else:
			_entry = Text.refused(skill, cell, preview.reason)
		refresh()
		return
	if preview != null and preview.command.cell == cell and skill != CombatCommand.GUST:
		return
	if skill == CombatCommand.GUST and session.state.unit_at(cell) != null \
			and session.state.terrain.get(cell) != CombatState.STEAM:
		gust_target = cell
		_entry = {"title": "Rafale : choisis le côté", "body": "Touche la case à gauche ou à droite, même bloquée ou hors grille n'empêche pas le choix."}
		preview = null
		refresh()
		return
	preview = session.preview(skill, cell)
	if preview.ok:
		_entry = Text.preview(session.state, preview)
		if Intent.shot_interrupted(preview.before, preview.after, preview.state_after):
			audio.play(Synth.INTERRUPTED)
		else:
			audio.play(Synth.PREVIEW)
		if session.note_preview(skill):
			_entry["body"] += "\nDéplacement débloqué."
	else:
		_entry = Text.refused(skill, cell, preview.reason)
	refresh()


func cancel() -> void:
	if locked or skill == &"":
		return
	_reset_selection()
	_default_entry()
	refresh()


func confirm() -> void:
	if locked or preview == null or not preview.ok:
		return
	var chosen: Preview = preview
	var before: CombatState = session.state.clone()
	_reset_selection()
	var events: Array[Dictionary] = session.confirm(chosen)
	if events.is_empty():
		_default_entry()
		refresh()
		return
	_entry = {"title": "%s…" % CombatCommand.label(chosen.command.skill), "body": ""}
	await _resolve(events, before, false)
	_default_entry()
	refresh()


func end_turn() -> void:
	if locked or skill != &"" or session.state.is_over():
		return
	var before: CombatState = session.state.clone()
	_reset_selection()
	var events: Array[Dictionary] = session.end_turn()
	_entry = {"title": "Tour ennemi", "body": "Les intentions se résolvent dans l'ordre."}
	await _resolve(events, before, true)
	_default_entry()
	if not session.state.is_over():
		_entry["body"] = "Tour %d. %s" % [before.turn, Text.recap(events, before)]
		if session.state.wave_waiting:
			_entry["body"] += " Vague en attente : les cases de renfort restent marquées."
			if session.state.wave_waits >= 3:
				_show_notice("Vague bloquée", "Les renforts n'ont pas pu apparaître. Reprendre la salle conserve la progression.",
					Palette.RED, "Reprendre", restart, "Continuer", _close_notice)
	refresh()


## L'état réel est déjà acquis et sauvegardé : seule l'animation se joue ici.
func _resolve(events: Array[Dictionary], before: CombatState, enemy_turn: bool) -> void:
	locked = true
	board.tactics.clear()
	_refresh_hud(before, enemy_turn)
	_refresh_labels()
	await board.play(events)
	board.sync(session.state)
	_refresh_labels()
	await get_tree().create_timer(SETTLE_TIME if enemy_turn else 0.12).timeout
	locked = false
	if session.state.is_over():
		_show_result()


func restart() -> void:
	if not locked:
		_launch(session.state.scenario, session.state.ap_max)


func _launch(scenario: StringName, ap: int) -> void:
	if locked:
		return
	var level: int = 2
	if session.state != null:
		level = session.state.knowledge_of(Scenarios.FAMILY_KILN)
	session.start(scenario, ap, level)
	board.set_theme(&"four")
	_hide_pages()
	menu.hide()
	notice.hide()
	_reset_selection()
	hud.set_skills(session.state.spells, session.state.weapon)
	board.sync(session.state)
	_default_entry()
	refresh()


func _reset_selection() -> void:
	skill = &""
	gust_target = IsoGrid.INVALID
	preview = null
	inspected = NO_UNIT


func _on_skip_guide() -> void:
	if locked:
		return
	session.finish_guide()
	session.save()
	if skill == &"":
		_default_entry()
	refresh()


# --- Menu et cartes modales ----------------------------------------------------------------------

func open_menu() -> void:
	if locked:
		return
	_reset_selection()
	if session.state != null:
		_default_entry()
	_refresh_menu()
	menu.show()
	refresh()


func close_menu() -> void:
	menu.hide()
	refresh()


func _refresh_menu() -> void:
	if session.state == null:
		menu.show_state(Scenarios.LEARNING, 3, 2, _motif)
		return
	menu.show_state(session.state.scenario, session.state.ap_max, session.state.knowledge_of(Scenarios.FAMILY_KILN), _motif)
	menu.show_spawn(_spawn_debug())


func _on_knowledge(level: int) -> void:
	if session.state == null:
		return
	session.set_knowledge(level)
	_default_entry()
	_refresh_menu()
	refresh()


func _on_settings() -> void:
	settings.save()
	audio.apply_settings()
	board.reduced_motion = settings.reduced_motion
	if session.state != null:
		board.sync(session.state)
	_refresh_menu()


func _show_result() -> void:
	if session.in_run:
		var won: bool = session.state.phase == CombatState.VICTORY
		var text: String = "Tour %d, %d PV restants." % [session.state.turn, session.state.hero().hp] if won \
			else "L'héroïne est tombée au tour %d." % session.state.turn
		_show_notice("Salle vaincue" if won else "Défaite", text, Palette.WATER if won else Palette.RED,
			"Continuer", _after_run_fight, "", _close_notice)
		return
	var won_training: bool = session.state.phase == CombatState.VICTORY
	var hp: int = session.state.hero().hp
	var text_training: String = "Tour %d, %d PV restants." % [session.state.turn, hp] if won_training \
		else "L'héroïne est tombée au tour %d." % session.state.turn
	_show_notice("Victoire" if won_training else "Défaite", text_training, Palette.WATER if won_training else Palette.RED,
		"Rejouer", restart, "Autre scénario", open_menu)


func _show_notice(title: String, text: String, color: Color, first: String, on_first: Callable,
		second: String, on_second: Callable) -> void:
	_notice_first = on_first
	_notice_second = on_second
	notice.present(title, text, color, first, second)


func _close_notice() -> void:
	notice.hide()


# --- Affichage -----------------------------------------------------------------------------------

func _default_entry() -> void:
	if session.state == null:
		return
	if session.state.is_over():
		_entry = {"title": "Combat terminé", "body": "Rejoue ou change de scénario."}
	elif session.guide_running() and session.move_locked():
		_entry = Text.guide(session.guide["onde"], session.guide["braise"])
	else:
		_entry = Text.idle(session.state, session.forecast())


func _shown_forecast() -> Forecast:
	return preview.after if preview != null and preview.ok else session.forecast()


func refresh() -> void:
	if locked or session.state == null:
		return
	_refresh_board()
	_refresh_hud(session.state, false)
	_refresh_labels()


func _refresh_board() -> void:
	var s: CombatState = session.state
	var aiming: bool = preview != null and preview.ok
	board.clear_ghosts()
	board.show_ground(preview.state_after.terrain if aiming else s.terrain, s.terrain)
	var layer: BoardView.TacticalLayer = board.tactics
	layer.clear()
	if s.is_over():
		board.reveal([])
		return
	var views: Dictionary = Intent.present_all(_shown_forecast(), preview.state_after if aiming else s)
	var focus: Array[Vector2i] = []
	layer.only_unit = inspected if s.unit(inspected) != null and inspected != CombatState.HERO_ID else NO_UNIT
	layer.intents = views
	layer.danger = Intent.threat_counts(views, layer.only_unit)
	if inspected != NO_UNIT:
		layer.inspected = s.unit(inspected).cell
		focus.append(layer.inspected)
	if s.wave_waiting:
		layer.waiting = s.pending_cells.duplicate()
	if skill != &"":
		if gust_target != IsoGrid.INVALID:
			layer.reach = []
			for dest: Vector2i in Rules.gust_destinations(s, gust_target, s.hero().cell):
				if IsoGrid.in_grid(dest):
					layer.reach.append(dest)
				else:
					layer.hints.append(gust_target)
		elif skill == CombatCommand.MOVE:
			layer.reach = Rules.valid_cells(s, skill)
		else:
			var overlay: Dictionary = Rules.range_overlay(s, skill)
			layer.reach = overlay["reach"]
			layer.hints = overlay["usable"]
			layer.blocked = overlay["blocked"]
			layer.too_close = overlay["too_close"]
		layer.accent = Palette.RED if skill == CombatCommand.EMBER else Palette.WATER
	if preview != null:
		layer.zone = Rules.effect_zone(s, preview.command.skill, preview.command.cell)
		if gust_target != IsoGrid.INVALID:
			layer.target = gust_target
			layer.target_ok = true
	if session.guide_running() and session.move_locked() and preview == null:
		if skill != CombatCommand.EMBER and not session.guide["onde"]:
			layer.hints.append(IsoGrid.parse_cell("D5"))
		if skill == CombatCommand.EMBER and not session.guide["braise"]:
			layer.hints.append(IsoGrid.parse_cell("D2"))
	if preview != null:
		layer.target = preview.command.cell
		layer.target_ok = preview.ok
		focus.append(preview.command.cell)
	if aiming:
		for event: Dictionary in preview.events:
			if event.get("type") == &"impact":
				layer.impacts.append(event["cell"])
		if skill == CombatCommand.MOVE:
			layer.path = preview.path
			layer.path_from = s.hero().cell
			board.add_ghost(CombatState.HERO_ID, preview.command.cell)
		for id: int in views:
			if views[id]["to"] != IsoGrid.INVALID and views[id]["to"] != views[id]["from"]:
				board.add_ghost(id, views[id]["to"])
	board.reveal(focus)
	layer.refresh()


func _refresh_hud(s: CombatState, enemy_turn: bool) -> void:
	var aiming: bool = preview != null and preview.ok
	hud.status.turn = s.turn
	hud.status.enemy_turn = enemy_turn
	hud.status.hp = s.hero().hp
	hud.status.hp_max = s.hero().hp_max
	hud.status.ap = 0 if enemy_turn else (session.state.ap if locked else s.ap)
	hud.status.ap_max = s.ap_max
	hud.status.spend = preview.cost if aiming else 0
	hud.status.queue_redraw()
	hud.say(_entry)
	var busy: bool = locked or s.is_over()
	for key: StringName in hud.skill_buttons:
		var blocked: bool = (key == CombatCommand.MOVE and session.move_locked())
		hud.skill_buttons[key].cost = "%d" % Rules.regles.skill_cost(key)
		hud.skill_buttons[key].update(skill == key, blocked or busy, busy)
	hud.end_button.update(false, false, busy or skill != &"")
	hud.cancel_button.update(false, false, busy or skill == &"")
	hud.confirm_button.update(false, false, busy or not aiming)
	hud.restart_button.visible = not session.in_run
	hud.restart_button.update(false, false, locked)
	hud.menu_button.update(false, false, locked)
	hud.place.text = _place_text()
	hud.place.visible = hud.place.text != ""
	hud.skip_button.visible = not busy and skill == &"" and session.guide_running() and session.move_locked()


func _refresh_labels() -> void:
	var list: Array[Dictionary] = []
	var aiming: bool = not locked and preview != null and preview.ok
	var s: CombatState = session.state
	var views: Dictionary = {}
	if not locked and not s.is_over():
		views = Intent.present_all(_shown_forecast(), preview.state_after if aiming else s)
	var faces: Dictionary = {}
	for actor: Actor in _living_actors():
		var tall: float = actor.head_height()
		faces[actor.id] = board_transform * Rect2(actor.position + Vector2(-20, -tall * 0.85), Vector2(40, tall * 0.6))
		var head: Vector2 = board_transform * (actor.position + Vector2(0, -actor.head_height()))
		var foot: Vector2 = board_transform * (actor.position + Vector2(44, -14))
		var hp_text: String = str(actor.shown_hp)
		var after: UnitState = preview.state_after.unit(actor.id) if aiming else null
		if aiming and (after == null or after.hp != actor.shown_hp):
			hp_text = "%d → %d" % [actor.shown_hp, after.hp if after != null else 0]
		var unit: UnitState = s.unit(actor.id)
		if unit != null and unit.shield > 0:
			hp_text = "%s +%d" % [hp_text, unit.shield]
		if actor.id == CombatState.HERO_ID:
			var later: int = Intent.predicted_hero_hp(preview.after, preview.state_after) if aiming else -1
			if later >= 0 and later != actor.shown_hp:
				hp_text = "%d → %d" % [actor.shown_hp, later]
			list.append(_chip(head, hp_text, &"pv", Palette.WATER, false, 80, actor.id))
			continue
		if views.has(actor.id):
			var view: Dictionary = views[actor.id]
			list.append(_chip(head, view["short"] if view["icon"] != &"inconnu" else "", view["icon"], Palette.tone(view["tone"]), false,
				100 if actor.id == inspected else 90 - actor.id, actor.id))
		list.append(_chip(foot, hp_text, &"pv", Palette.INK, true, 60 - actor.id, actor.id))
	if aiming and skill == CombatCommand.MOVE:
		list.append(_chip(board_transform * (IsoGrid.center(preview.command.cell) + Vector2(0, 26)), str(preview.cost), &"pa", Palette.WATER, true, 85))
	if not locked and not s.is_over():
		var danger: Dictionary = board.tactics.danger
		for cell: Vector2i in danger:
			if int(danger[cell]) > 1:
				list.append(_chip(board_transform * (IsoGrid.center(cell) + Vector2(-34, 4)), "×%d" % danger[cell], &"menace", Palette.RED, true, 70))
	labels.show_labels(list, _board_area.grow_individual(-2, 0, -2, 0), faces)


func _living_actors() -> Array[Actor]:
	var list: Array[Actor] = []
	for id: int in range(16):
		var actor: Actor = board.unit_actor(id)
		if actor != null and not actor.leaving and actor.shown_hp > 0:
			list.append(actor)
	return list


func _chip(anchor: Vector2, text: String, icon: StringName, color: Color, below: bool, priority: int, owner_id: int = NO_UNIT) -> Dictionary:
	return {"anchor": anchor, "text": text, "icon": icon, "color": color, "below": below, "priority": priority, "owner": owner_id}


# --- Run -----------------------------------------------------------------------------------------

func _page_open() -> bool:
	return home.visible or hub.visible or bonus_page.visible or report.visible or trees.visible


func _hide_pages() -> void:
	home.hide()
	hub.hide()
	bonus_page.hide()
	report.hide()
	trees.hide()


func _show_home() -> void:
	_hide_pages()
	menu.hide()
	notice.hide()
	_reset_selection()
	var run_label: String = ""
	var can_resume: bool = session.run != null
	if session.run_in_progress():
		run_label = "%d / %d PV · %s" % [session.run.hp, session.run.hp_max(), _run_place(session.run)]
	elif can_resume:
		run_label = "Bilan · %s" % ("victoire" if session.run.is_won() else "défaite")
	home.show_home(can_resume, run_label, session.training != null, session.meta)


func _go_home() -> void:
	if locked:
		return
	_save_now()
	_show_home()


func _on_new_run() -> void:
	if session.run_in_progress():
		_show_notice("Nouvelle run", "La run en cours sera remplacée.", Palette.RED,
			"Remplacer", _begin_run, "Annuler", _close_notice)
		return
	_begin_run()


func _begin_run() -> void:
	notice.hide()
	session.begin_run(int(Time.get_unix_time_from_system()))
	_show_hub()


func _on_resume_run() -> void:
	if session.run == null:
		return
	match session.run.phase:
		RunState.COMBAT:
			_enter_run_combat()
		RunState.ROOM_BONUS, RunState.EXIT_BONUS:
			_hide_pages()
			bonus_page.show_choice(session.run)
		RunState.REPORT:
			_show_report()
		_:
			_show_hub()


func _on_resume_training() -> void:
	if session.training == null:
		return
	session.open_training()
	_hide_pages()
	_reset_selection()
	board.sync(session.state)
	_default_entry()
	if not session.state.is_over() and not session.guide_running():
		_entry["body"] = "Combat repris.\n%s" % _entry["body"]
	if session.state.is_over():
		_show_result()
	refresh()


func _show_hub() -> void:
	_hide_pages()
	hub.show_hub(session.run)


func _on_spells(first: StringName, second: StringName) -> void:
	if session.run != null:
		var third: StringName = &""
		if session.run.spells.size() > 2:
			third = session.run.spells[2]
		RunRules.choose_spells(session.run, first, second, third)
		session.save()


func _on_dungeon(family: StringName) -> void:
	if session.run != null and session.run.order.is_empty():
		RunRules.choose_order(session.run, family)
		session.save()
		_show_hub()
		return
	if session.enter_stage(family):
		_enter_run_combat()


func _on_enter_stage() -> void:
	if session.enter_stage(&""):
		_enter_run_combat()


func _enter_run_combat() -> void:
	if not session.open_run_combat():
		_show_hub()
		return
	_hide_pages()
	notice.hide()
	_reset_selection()
	hud.set_skills(session.state.spells, session.state.weapon)
	board.sync(session.state)
	board.set_theme(session.run.place() if session.run != null else &"four")
	_default_entry()
	_motif = _motif_for(session.state)
	audio.set_motif(_motif)
	refresh()


func _after_run_fight() -> void:
	notice.hide()
	match session.run.phase:
		RunState.ROOM_BONUS, RunState.EXIT_BONUS:
			_hide_pages()
			bonus_page.show_choice(session.run)
		RunState.REPORT:
			_show_report()
		_:
			_show_hub()


func _on_bonus(key: String) -> void:
	if not session.choose_bonus(key):
		return
	if session.run.phase == RunState.COMBAT:
		_enter_run_combat()
	else:
		_show_hub()


func _show_report() -> void:
	_hide_pages()
	session.settle_report()
	report.show_report(session.run, session.meta, session.fresh_achievements)


func _show_trees() -> void:
	_hide_pages()
	trees.show_trees(session.meta)


func _on_unlock(id: String) -> void:
	session.unlock_node(id)
	_show_trees()


func _on_refund(id: String) -> void:
	session.refund_node(id)
	_show_trees()


func _on_equip(id: String, level: int) -> void:
	var Talents = load("res://scripts/core/talents.gd")
	if session.run_in_progress():
		return
	Talents.equip(session.meta, id, level)
	session.save()
	_show_trees()


func _on_weapon(weapon: String) -> void:
	if session.run_in_progress():
		return
	session.meta.weapon = weapon
	session.save()
	_show_trees()


func _on_reset_talents() -> void:
	_show_notice("Tout réinitialiser", "Tous les nœuds sont rendus et les points restitués.",
		Palette.WATER, "Réinitialiser", _confirm_reset_talents, "Annuler", _close_notice)


func _confirm_reset_talents() -> void:
	notice.hide()
	session.reset_talents()
	_show_trees()


func _on_points_adjusted(delta: int) -> void:
	session.adjust_points(delta)
	_show_trees()


func _on_intents() -> void:
	session.set_full_intents(not session.meta.full_intents)
	_show_home()


func _place_text() -> String:
	if session.state == null:
		return ""
	if session.in_run and session.run != null:
		var text: String = "%s · salle %d" % [_run_place(session.run), session.run.room + 1]
		if session.state.waves_total > 0:
			var seals: int = session.state.seals_left()
			if seals > 0:
				text += " · vague %d · %d sceau%s · manche %d" % [
					session.state.current_wave(), seals, "x" if seals > 1 else "", session.state.turn]
				if not session.state.wave2_spawned:
					text += " · renforts %d" % maxi(0, 6 - session.state.turn)
				text += " · %d vivant%s" % [session.state.minions().size(),
					"" if session.state.minions().size() == 1 else "s"]
			else:
				text += " · Gardien ouvert"
		return text
	if Scenarios.MAPS.has(session.state.scenario):
		return Scenarios.MAPS[session.state.scenario]["title"]
	return ""


func _run_place(run: RunState) -> String:
	return Dungeons.TITLES.get(run.place(), "Hub")


func _motif_for(s: CombatState) -> StringName:
	if s.waves_total > 0:
		var wave: int = s.current_wave()
		if wave == 2 and s.waves.is_empty() and not s.minions().is_empty():
			return s.minions()[0].family
		if wave == 1 and not s.minions().is_empty():
			return s.minions()[0].family
		return &"four"
	if not s.enemies().is_empty() and s.enemies()[0].family == Scenarios.FAMILY_MARSH:
		return &"marais"
	return &"four"


func _spawn_debug() -> String:
	var s: CombatState = session.state
	if s == null or s.spawn_report.is_empty():
		return "Placement : cartes d'entraînement fixes."
	var names: PackedStringArray = PackedStringArray()
	for cell: Vector2i in s.pending_cells:
		names.append(IsoGrid.cell_name(cell))
	var kept: PackedStringArray = PackedStringArray()
	for id: Variant in s.spawn_assign:
		var cell: Variant = s.spawn_assign[id]
		if cell is Vector2i:
			kept.append("%s→%s" % [id, IsoGrid.cell_name(cell)])
	return "Candidates %s · retenues %s · valides %d · rejets %d · graine %d" % [
		", ".join(names), ", ".join(kept), int(s.spawn_report.get("valid", 0)),
		(s.spawn_report.get("rejected", []) as Array).size(), s.spawn_seed]


func _on_test_talents() -> void:
	var Talents = load("res://scripts/core/talents.gd")
	for id: String in Talents.IDS:
		session.meta.levels[id] = int(Talents.node(id)["max"])
	Talents.apply_profile(session.meta, "tout")
	session.save()
	_refresh_menu()


func _on_replay_spawn() -> void:
	session.replay_spawn()
	_launch_ready()


func _on_reroll_spawn() -> void:
	session.reroll_spawn()
	_launch_ready()


func _on_historical_spawn() -> void:
	session.force_historical()
	_launch_ready()


func _launch_ready() -> void:
	board.set_theme(&"four")
	_hide_pages()
	menu.hide()
	notice.hide()
	_reset_selection()
	hud.set_skills(session.state.spells, session.state.weapon)
	board.sync(session.state)
	_default_entry()
	refresh()
