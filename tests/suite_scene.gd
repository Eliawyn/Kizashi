extends "res://tests/suite_base.gd"
## Tests de la vraie scène : les événements passent par la fenêtre, comme ceux d'un joueur.

const SCENE: PackedScene = preload("res://scenes/combat.tscn")
const Scene := preload("res://scripts/ui/combat_scene.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Synth := preload("res://scripts/audio/synth.gd")
const LabelLayout := preload("res://scripts/view/label_layout.gd")
const Actor := preload("res://scripts/view/actor.gd")

const PORTRAITS: Array[Vector2i] = [Vector2i(390, 844), Vector2i(360, 640), Vector2i(430, 932)]

var scene: Scene


func _open(folder: String, size: Vector2i = Vector2i(390, 844), scenario: StringName = &"", ap: int = 0,
		calm: bool = true, insets: Vector4 = Vector4(-1, -1, -1, -1)) -> void:
	tree.root.size = size
	scene = SCENE.instantiate()
	scene.data_folder = folder
	scene.forced_insets = insets
	tree.root.add_child(scene)
	scene.settings.reduced_motion = calm
	scene.board.reduced_motion = calm
	scene._launch(scenario if scenario != &"" else Scenarios.LEARNING, ap)
	scene._on_skip_guide()
	await _frames(3)


func _close() -> void:
	scene.queue_free()
	await _frames(2)


func _frames(count: int) -> void:
	for i: int in range(count):
		await tree.process_frame


func _settle() -> void:
	var guard: int = 0
	while scene.locked and guard < 4000:
		guard += 1
		await tree.process_frame
	await _frames(1)


func _mouse(point: Vector2, pressed: bool, device: int = 0) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	event.device = device
	event.position = point * scene._pixel_ratio
	event.global_position = event.position
	tree.root.push_input(event)


func _move(point: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = point * scene._pixel_ratio
	event.global_position = event.position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	tree.root.push_input(event)


func _click(point: Vector2) -> void:
	_mouse(point, true)
	_mouse(point, false)


func _cell_point(name: String) -> Vector2:
	return scene.board_transform * IsoGrid.center(at(name))


func _press(button: Control) -> void:
	_click(button.get_global_rect().get_center())


func test_63_dalles_touchables_aux_trois_formats() -> void:
	for size: Vector2i in PORTRAITS + [Vector2i(1080, 2340), Vector2i(1200, 800)] as Array[Vector2i]:
		await _open(fresh_folder("formats"), size)
		_press(scene.hud.skill_buttons[&"onde"])
		equal(scene.skill, &"onde", "sort choisi en %s" % size)
		for i: int in range(63):
			var name: String = IsoGrid.cell_name(Vector2i(i % 7, i / 7))
			_click(_cell_point(name))
			check(scene.preview != null and scene.preview.command.cell == at(name), "%s en %s" % [name, size])
		equal(scene.session.state.ap, 3, "aucun PA dépensé")
		await _close()


func test_mise_en_page_aux_trois_formats() -> void:
	for size: Vector2i in PORTRAITS:
		for insets: Vector4 in [Vector4.ZERO, Vector4(0, 40, 0, 24)]:
			await _open(fresh_folder("cadre"), size, &"", 0, true, insets)
			var screen: Rect2 = Rect2(insets.x, insets.y, size.x - insets.x - insets.z, size.y - insets.y - insets.w)
			var strip: Rect2 = scene.hud.status.get_global_rect()
			var bottom: Rect2 = scene.hud.bottom_rect()
			var plate: Rect2 = scene.board_transform * Rect2(29, 86, 784, 464 + 27)
			check(screen.encloses(plate), "plateau entier en %s" % size)
			check(not plate.intersects(bottom) and not plate.intersects(strip), "plateau dégagé en %s, marges %s" % [size, insets])
			check(screen.encloses(strip) and screen.encloses(bottom), "panneaux dans la zone sûre")
			for b: Control in scene.hud.all_buttons():
				if b.is_visible_in_tree():
					var r: Rect2 = b.get_global_rect()
					check(r.size.x >= 44.0 and r.size.y >= 44.0, "taille de %s en %s : %s" % [b.get("caption"), size, r.size])
					check(screen.encloses(r), "bouton dans l'écran")
			await _close()


func test_textures_sous_la_limite_telephone() -> void:
	await _open(fresh_folder("telephone"), Vector2i(1080, 2340))
	var decor: Vector2 = scene._decor.sprite.texture.get_size()
	var plateau: Vector2 = scene.board._base.sprite.texture.get_size()
	check(decor.x <= 2048.0 and decor.y <= 2048.0, "décor dans la limite : %s" % decor)
	check(plateau.x <= 2048.0 and plateau.y <= 2048.0, "plateau dans la limite : %s" % plateau)
	check(decor.x >= 2.0 and decor.y >= 2.0 and plateau.x >= 2.0 and plateau.y >= 2.0, "textures non vides")
	await _close()


func test_textes_entiers_aux_trois_formats() -> void:
	for size: Vector2i in PORTRAITS:
		await _open(fresh_folder("textes"), size, Scenarios.REINFORCED, 4)
		for skill: StringName in CombatCommand.ALL:
			scene._on_skill(skill)
			_check_text(size)
			for i: int in range(63):
				scene._aim(Vector2i(i % 7, i / 7))
				_check_text(size)
			scene.cancel()
		for id: int in range(4):
			scene.inspect_at(scene.board_transform * IsoGrid.center(scene.session.state.unit(id).cell))
			_check_text(size)
		await _close()


func _check_text(size: Vector2i) -> void:
	var body: Label = scene.hud.body
	var title: Label = scene.hud.title
	check(body.get_line_count() * body.get_line_height() <= body.size.y + 1.0,
		"texte trop haut en %s : %s" % [size, body.text.replace("\n", " | ")])
	var width: float = title.get_theme_font("font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		title.get_theme_font_size("font_size")).x
	check(width <= title.size.x, "titre coupé en %s : %s" % [size, title.text])


func test_etiquettes_jamais_coupees_ni_superposees() -> void:
	for size: Vector2i in PORTRAITS:
		for scenario: StringName in Scenarios.MAPS:
			await _open(fresh_folder("etiquettes"), size, scenario, 4)
			_check_labels("%s %s repos" % [size, scenario])
			for skill: StringName in CombatCommand.ALL:
				scene._on_skill(skill)
				for cell: Vector2i in Rules.valid_cells(scene.session.state, skill):
					scene._aim(cell)
					_check_labels("%s %s %s %s" % [size, scenario, skill, IsoGrid.cell_name(cell)])
				scene.cancel()
			await _close()


func _check_labels(context: String) -> void:
	var placed: Array[Dictionary] = scene.labels.placed
	check(placed.size() >= 3, "étiquettes présentes")
	for i: int in range(placed.size()):
		var rect: Rect2 = placed[i]["rect"]
		check(scene.labels.bounds.grow(0.5).encloses(rect), "étiquette coupée, %s" % context)
		for j: int in range(i):
			check(not rect.intersects(placed[j]["rect"]), "étiquettes superposées, %s" % context)


func test_bandeau_sans_chevauchement() -> void:
	for size: Vector2i in PORTRAITS:
		await _open(fresh_folder("bandeau"), size, Scenarios.LEARNING, 4)
		var strip: Hud.StatusStrip = scene.hud.status
		for turn: int in [1, 9, 12]:
			strip.turn = turn
			var fit: Dictionary = strip.measure()
			check(fit["hp_x"] + fit["hp_width"] < fit["ap_x"], "PV et PA distincts en %s, tour %d" % [size, turn])
			check(int(fit["font_size"]) >= 13, "bandeau lisible en %s : %s" % [size, fit["font_size"]])
		await _close()


func test_etiquettes_degagent_les_silhouettes() -> void:
	var requests: Array[Dictionary] = [{"rect": Rect2(40, 40, 40, 20), "small": Vector2(20, 20), "owner": 0}]
	var area: Rect2 = Rect2(0, 0, 200, 200)
	var face: Rect2 = Rect2(50, 20, 40, 40)
	check(LabelLayout.place(requests, area, {0: face})[0]["rect"] == requests[0]["rect"], "sa propre silhouette ne gêne pas")
	check(not (LabelLayout.place(requests, area, {1: face})[0]["rect"] as Rect2).intersects(face), "celle d'un autre est évitée")


func test_placement_reduit_en_dernier_recours() -> void:
	var requests: Array[Dictionary] = []
	for i: int in range(4):
		requests.append({"rect": Rect2(10, 10, 80, 20), "small": Vector2(20, 20)})
	var result: Array[Dictionary] = LabelLayout.place(requests, Rect2(0, 0, 100, 64))
	check(not result[0]["reduced"] and not result[0]["moved"], "la première garde sa place")
	check(result[1]["moved"] and not result[1]["reduced"], "la suivante se décale")
	check(result[3]["reduced"], "la dernière devient une icône")


func test_boutons_sans_effet_sur_la_grille() -> void:
	await _open(fresh_folder("boutons"))
	_press(scene.hud.skill_buttons[&"onde"])
	_click(_cell_point("D6"))
	equal(scene.preview.command.cell, at("D6"), "aperçu en D6")
	# Le bandeau de message et un bouton indisponible absorbent le toucher.
	_click(scene.hud.message_rect().get_center())
	_press(scene.hud.end_button)
	check(scene.preview != null and scene.preview.command.cell == at("D6"), "aperçu inchangé")
	equal(scene.session.state.turn, 1, "Fin du tour indisponible pendant l'aperçu")
	scene.open_menu()
	_click(_cell_point("D7"))
	equal(scene.inspected, -1, "le menu masque le plateau")
	await _close()


func test_toucher_hors_plateau() -> void:
	await _open(fresh_folder("hors"))
	_press(scene.hud.skill_buttons[&"onde"])
	_click(_cell_point("D6"))
	for local: Vector2 in [Vector2(12, 12), Vector2(830, 60), IsoGrid.center(at("G9")) + Vector2(-20, 42)]:
		_click(scene.board_transform * local)
		equal(scene.preview.command.cell, at("D6"), "coin vide ou paroi : rien ne change")
	await _close()


func test_parcours_onde_complet() -> void:
	for size: Vector2i in PORTRAITS:
		await _open(fresh_folder("parcours"), size)
		var before: String = scene.session.state.fingerprint()
		_press(scene.hud.skill_buttons[&"onde"])
		check(scene.hud.confirm_button.disabled, "Confirmer attend une dalle")
		_click(_cell_point("D5"))
		check(scene.board.ghost_cells().size() >= 1, "silhouette translucide après l'Onde")
		equal(scene.board.unit_actor(1).position, IsoGrid.center(at("D2")), "le Bec reste en D2")
		check(str(scene.board.tactics.intents[1]["short"]).begins_with("Étincelle") \
			or str(scene.board.tactics.intents[1]["short"]).begins_with("Pas"), "le Bec se replace")
		_press(scene.hud.cancel_button)
		equal(scene.session.state.fingerprint(), before, "annulation : état identique")
		equal(scene.board.tactics.danger.size(), 5, "D4 à D8 de nouveau hachurés")
		equal(scene.board.ghost_cells().size(), 0, "silhouette retirée")
		_press(scene.hud.skill_buttons[&"onde"])
		_click(_cell_point("D5"))
		_press(scene.hud.confirm_button)
		await _settle()
		equal(scene.session.state.ap, 1, "2 PA payés")
		_press(scene.hud.end_button)
		await _settle()
		equal(scene.session.state.hero().hp, 51, "étincelle après vapeur")
		check(scene.session.state.unit(1).cell != at("D2"), "le Bec a avancé")
		equal(scene.session.state.terrain, {}, "vapeur dissipée")
		await _close()


func test_double_evenement_un_seul_paiement() -> void:
	await _open(fresh_folder("doublon"), Vector2i(390, 844), Scenarios.LEARNING, 4)
	_press(scene.hud.skill_buttons[&"onde"])
	_click(_cell_point("D5"))
	var point: Vector2 = scene.hud.confirm_button.get_global_rect().get_center()
	# Toucher réel, souris émulée, puis second clic immédiat.
	for pressed: bool in [true, false]:
		var touch: InputEventScreenTouch = InputEventScreenTouch.new()
		touch.pressed = pressed
		touch.position = point
		tree.root.push_input(touch)
		_mouse(point, pressed, InputEvent.DEVICE_ID_EMULATION)
	_click(point)
	await _settle()
	equal(scene.session.state.ap, 2, "4 - 2")
	equal(scene.session.state.revision, 1, "une seule commande")
	await _close()


func test_double_clic_fin_de_tour() -> void:
	await _open(fresh_folder("doublefin"))
	_press(scene.hud.end_button)
	_press(scene.hud.end_button)
	await _frames(4)
	_press(scene.hud.end_button)
	await _settle()
	equal(scene.session.state.turn, 2, "un seul tour résolu")
	equal(scene.session.state.hero().hp, 45, "un seul tir")
	await _close()


func test_commandes_verrouillees_pendant_la_resolution() -> void:
	await _open(fresh_folder("verrou"), Vector2i(390, 844), &"", 0, false)
	_press(scene.hud.end_button)
	await _frames(2)
	check(scene.locked, "résolution en cours")
	var resolved: String = scene.session.state.fingerprint()
	_press(scene.hud.skill_buttons[&"onde"])
	_click(_cell_point("D7"))
	_press(scene.hud.restart_button)
	equal(scene.skill, &"", "aucune compétence")
	equal(scene.session.state.fingerprint(), resolved, "état intouché")
	# Fermer ici doit laisser la phase ennemie déjà acquise.
	var again: Session = Session.new(SaveStore.new(scene.data_folder))
	again.resume()
	equal(again.state.fingerprint(), resolved, "sauvegardé avant la fin de l'animation")
	await _settle()
	await _close()


func test_glissement_sans_validation() -> void:
	await _open(fresh_folder("glisse"))
	_press(scene.hud.skill_buttons[&"onde"])
	_mouse(_cell_point("D7"), true)
	equal(scene.preview.command.cell, at("D7"), "départ")
	_move(_cell_point("D6"))
	_move(_cell_point("D5"))
	equal(scene.preview.command.cell, at("D5"), "la visée suit le doigt")
	var count: int = scene.audio.play_count
	_move(_cell_point("D5") + Vector2(2, 1))
	equal(scene.audio.play_count, count, "aucun son sans changement visible")
	_mouse(_cell_point("D5"), false)
	equal(scene.session.state.ap, 3, "rien n'est validé au relâchement")
	check(scene.preview != null, "l'aperçu reste ouvert")
	await _close()


func test_case_invalide_expliquee() -> void:
	await _open(fresh_folder("invalide"))
	_press(scene.hud.skill_buttons[&"onde"])
	_click(_cell_point("D5"))
	check(not scene.hud.confirm_button.disabled, "valide")
	_click(_cell_point("D3"))
	check(scene.hud.confirm_button.disabled, "Confirmer désactivé")
	check(scene.hud.body.text.contains("Hors de portée"), "raison affichée")
	check(scene.hud.title.text.contains("D3"), "coordonnée affichée")
	_press(scene.hud.confirm_button)
	equal(scene.session.state.ap, 3, "rien n'est payé")
	await _close()


func test_loupe_en_appui_maintenu() -> void:
	await _open(fresh_folder("loupe"))
	var before: String = scene.session.state.fingerprint()
	_press(scene.hud.skill_buttons[&"onde"])
	var finger: Vector2 = _cell_point("D6")
	_mouse(finger, true)
	check(not scene.loupe.visible, "pas de loupe sur un appui bref")
	await tree.create_timer(0.5).timeout
	check(scene.loupe.visible, "loupe ouverte")
	check(scene.loupe.disc().end.y < finger.y, "au-dessus du doigt")
	_mouse(finger, false)
	check(not scene.loupe.visible, "fermée au relâchement")
	equal(scene.session.state.fingerprint(), before, "simulation inchangée")
	await _close()


func test_inspection_et_isolement() -> void:
	await _open(fresh_folder("inspection"), Vector2i(390, 844), Scenarios.DIAGNOSTIC_OPEN)
	equal(scene.board.tactics.danger[at("D8")], 2, "deux tirs convergent")
	# Toucher le corps de la silhouette, au-dessus de sa dalle.
	_click(scene.board_transform * (IsoGrid.center(at("G8")) + Vector2(0, -44)))
	equal(scene.inspected, 2, "Bec de G8 inspecté")
	check(scene.board.tactics.danger.has(at("E8")) and not scene.board.tactics.danger.has(at("D4")), "seul son trajet")
	check(scene.hud.body.text.contains("9 dégâts"), "valeurs complètes")
	_click(scene.board_transform * (IsoGrid.center(at("G8")) + Vector2(0, -44)))
	equal(scene.inspected, -1, "second toucher : vue d'ensemble")
	await _close()


func test_ciblage_prioritaire_sur_la_silhouette() -> void:
	await _open(fresh_folder("losange"))
	# Ce point est sur le chapeau de l'héroïne, mais appartient au losange d'une autre dalle.
	var point: Vector2 = scene.board_transform * (IsoGrid.center(at("D8")) + Vector2(0, -60))
	var under: Vector2i = IsoGrid.screen_to_cell(scene.board_transform, point)
	_click(point)
	equal(scene.inspected, 0, "hors ciblage : la silhouette")
	_press(scene.hud.skill_buttons[&"onde"])
	_click(point)
	equal(scene.preview.command.cell, under, "en ciblage : le losange")
	await _close()


func test_connaissance_masquee_a_l_ecran() -> void:
	var secret: RegEx = RegEx.create_from_string("Tir|Pas [A-G]|Charge|dégât|D3|→")
	for level: int in [0, 1]:
		await _open(fresh_folder("savoir%d" % level))
		scene._on_knowledge(level)
		var hidden_before: String = _screen_signature()
		check(level == 1 or secret.search(hidden_before) == null, "repos, niveau %d : %s" % [level, hidden_before])
		var played: int = scene.audio.play_count
		_press(scene.hud.skill_buttons[&"onde"])
		_click(_cell_point("D5"))
		equal(scene.board.tactics.danger, {}, "aucune case révélée")
		equal(scene.board.ghost_cells().size(), 0, "aucune silhouette d'arrivée")
		equal(scene.audio.play_count, played + 1, "un son")
		equal(scene.audio.last_played, Synth.PREVIEW if level == 0 else Synth.INTERRUPTED, "son du niveau %d" % level)
		if level == 0:
			for r: Dictionary in scene.labels.requests:
				check(secret.search(r["text"]) == null, "étiquette : %s" % r["text"])
			check(not scene.hud.body.text.contains("Bec"), "aucun changement signalé")
		check(scene.hud.body.text.contains("non révélé"), "limite annoncée")
		await _close()


func _screen_signature() -> String:
	var parts: PackedStringArray = PackedStringArray([scene.hud.title.text, scene.hud.body.text])
	for r: Dictionary in scene.labels.requests:
		parts.append("%s/%s" % [r["icon"], r["text"]])
	return " ".join(parts)


func test_tri_devant_puis_derriere_un_rocher() -> void:
	await _open(fresh_folder("tri"), Vector2i(390, 844), &"", 0, false)
	var state: CombatState = scene.session.state
	var rock: Actor = scene.board.rock_actor(at("E6"))
	state.hero().cell = at("E5")
	scene.board.sync(state)
	var hero: Actor = scene.board.unit_actor(0)
	check(hero.get_index() < rock.get_index(), "E5 : dessinée derrière le rocher")
	scene.board.reveal([at("E5")])
	# Contournement animé par D5, D6, D7 puis E7.
	var path: Array[Vector2i] = [at("D5"), at("D6"), at("D7"), at("E7")]
	await scene.board.play([{"type": &"move", "unit": 0, "path": path, "charge": false}])
	scene.board.sort_actors()
	check(hero.get_index() > rock.get_index(), "E7 : dessinée devant")
	equal(hero.position, IsoGrid.center(at("E7")), "position finale")
	check(hero.body.position.is_zero_approx(), "le rebond revient à zéro")
	await _close()


func test_animations_reduites_memes_positions() -> void:
	var finals: Array[String] = []
	for calm: bool in [false, true]:
		await _open(fresh_folder("calme"), Vector2i(390, 844), Scenarios.DIAGNOSTIC, 0, calm)
		scene.end_turn()
		await _settle()
		var lines: PackedStringArray = PackedStringArray()
		for u: UnitState in scene.session.state.units:
			var actor: Actor = scene.board.unit_actor(u.id)
			equal(actor.position, IsoGrid.center(u.cell), "acteur aligné sur l'état")
			equal(actor.shown_hp, u.hp, "PV affichés")
			lines.append("%d %s %d" % [u.id, actor.position, u.hp])
		finals.append(" ".join(lines) + scene.session.state.fingerprint())
		await _close()
	equal(finals[0], finals[1], "même issue avec et sans animation")


func test_guide_et_passer() -> void:
	tree.root.size = Vector2i(390, 844)
	scene = SCENE.instantiate()
	scene.data_folder = fresh_folder("guidage")
	tree.root.add_child(scene)
	scene._launch(Scenarios.LEARNING, 0)
	await _frames(3)
	check(scene.hud.skip_button.visible, "Passer proposé d'emblée")
	_press(scene.hud.skill_buttons[&"pas"])
	equal(scene.skill, &"", "Pas attend la comparaison")
	_press(scene.hud.skill_buttons[&"onde"])
	_click(_cell_point("D5"))
	_press(scene.hud.cancel_button)
	_press(scene.hud.skill_buttons[&"braise"])
	_click(_cell_point("D2"))
	_press(scene.hud.cancel_button)
	_press(scene.hud.skill_buttons[&"pas"])
	equal(scene.skill, &"pas", "débloqué après les deux aperçus")
	scene.cancel()
	scene.session.reset_guide()
	scene._launch(Scenarios.LEARNING, 3)
	await _frames(2)
	_press(scene.hud.skip_button)
	_press(scene.hud.skill_buttons[&"pas"])
	equal(scene.skill, &"pas", "Passer débloque aussitôt")
	await _close()


func test_reprise_par_la_scene() -> void:
	var folder: String = fresh_folder("scenereprise")
	await _open(folder)
	_press(scene.hud.skill_buttons[&"onde"])
	_click(_cell_point("D5"))
	_press(scene.hud.confirm_button)
	await _settle()
	var expected: String = scene.session.state.fingerprint()
	await _close()
	scene = SCENE.instantiate()
	scene.data_folder = folder
	tree.root.add_child(scene)
	await _frames(2)
	check(scene.home.visible, "le jeu rouvre à l'accueil")
	scene._on_resume_training()
	await _frames(2)
	equal(scene.session.state.fingerprint(), expected, "même combat au redémarrage")
	check(scene.hud.body.text.contains("Combat repris"), "reprise annoncée")
	await _close()


func test_sauvegarde_irrecuperable_proposee() -> void:
	var folder: String = fresh_folder("scenecassee")
	var file: FileAccess = FileAccess.open(SaveStore.new(folder).main_path(), FileAccess.WRITE)
	file.store_string("???")
	file.close()
	scene = SCENE.instantiate()
	scene.data_folder = folder
	tree.root.add_child(scene)
	await _frames(2)
	check(scene.notice.visible, "avertissement affiché")
	_press(scene.notice.primary)
	check(not scene.notice.visible, "accueil utilisable")
	check(scene.home.visible, "accueil après sauvegarde abîmée")
	scene._launch(Scenarios.LEARNING, 0)
	equal(scene.session.state.hero().hp, 54, "état neuf")
	await _close()


func test_victoire_defaite_et_rejouer() -> void:
	await _open(fresh_folder("issue"))
	scene.session.state.unit(1).hp = 4
	_press(scene.hud.skill_buttons[&"braise"])
	_click(_cell_point("D2"))
	_press(scene.hud.confirm_button)
	await _settle()
	equal(scene.session.state.phase, CombatState.VICTORY, "victoire")
	check(scene.notice.visible, "carte de fin")
	await _frames(2)
	_press(scene.notice.primary)
	equal(scene.session.state.hero().hp, 54, "combat relancé")
	equal(scene.session.state.unit(1).hp, 21, "Bec rétabli")
	check(not scene.notice.visible, "carte fermée")
	scene.session.state.hero().hp = 3
	scene.session._adopt(scene.session.state)
	_press(scene.hud.end_button)
	await _settle()
	equal(scene.session.state.phase, CombatState.DEFEAT, "défaite")
	check(scene.notice.visible, "carte de fin")
	await _close()


func test_menu_variantes() -> void:
	await _open(fresh_folder("menu"), Vector2i(360, 640))
	_press(scene.hud.menu_button)
	check(scene.menu.visible, "menu ouvert")
	await _frames(2)
	_press(scene.menu.buttons["pa4"])
	equal(scene.session.state.ap_max, 4, "variante 4 PA")
	check(not scene.menu.visible, "combat relancé")
	for id: StringName in Scenarios.MAPS:
		scene.menu.scenario_chosen.emit(id)
		equal(scene.session.state.scenario, id, "scénario %s" % id)
		equal(scene.session.state.ap_max, 4, "PA conservés")
	await _close()
