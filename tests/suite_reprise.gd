extends "res://tests/suite_base.gd"


func _reload(session: Session) -> Session:
	var other: Session = Session.new(SaveStore.new(session.store.folder))
	other.resume()
	return other


func _corrupt(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_apercu_annule_etat_identique() -> void:
	var session: Session = fresh_session("apercu")
	var state_before: String = session.state.fingerprint()
	var save_before: String = FileAccess.get_file_as_string(session.store.main_path())
	var p: Session.Preview = session.preview(&"onde", at("D5"))
	equal(p.after.action_of(1).type, EnemyAction.SPARK, "aperçu calculé")
	equal(session.state.fingerprint(), state_before, "PV, PA, générateur et terrain")
	equal(FileAccess.get_file_as_string(session.store.main_path()), save_before, "sauvegarde intacte")
	equal(session.forecast().action_of(1).type, EnemyAction.SHOT, "intention initiale rétablie")


func test_double_confirmation() -> void:
	var session: Session = fresh_session("double", Scenarios.LEARNING, 4)
	var p: Session.Preview = session.preview(&"onde", at("D5"))
	check(not session.confirm(p).is_empty(), "première confirmation")
	equal(session.confirm(p).size(), 0, "seconde confirmation")
	equal(session.state.ap, 2, "un seul paiement")


func test_apercu_perime_apres_fin_de_tour() -> void:
	var session: Session = fresh_session("perime")
	var p: Session.Preview = session.preview(&"onde", at("D5"))
	session.end_turn()
	equal(session.confirm(p).size(), 0, "aperçu du tour précédent refusé")


func test_reprise_apres_depense_de_pa() -> void:
	var session: Session = fresh_session("pa")
	session.confirm(session.preview(&"onde", at("D5")))
	var other: Session = _reload(session)
	equal(other.state.fingerprint(), session.state.fingerprint(), "état identique")
	equal(other.state.ap, 1, "PA dépensés")
	equal(other.state.used_spells, [&"onde"] as Array[StringName], "sort marqué utilisé")
	equal(other.state.terrain[at("D5")], CombatState.STEAM, "vapeur conservée")


func test_reprise_apres_phase_ennemie() -> void:
	var session: Session = fresh_session("phase")
	session.end_turn()
	var other: Session = _reload(session)
	equal(other.state.hero().hp, 45, "dégâts appliqués une fois")
	equal(other.state.turn, 2, "tour suivant")
	equal(_reload(other).state.hero().hp, 45, "deuxième reprise : rien n'est rejoué")


func test_fichier_principal_invalide() -> void:
	var session: Session = fresh_session("secours")
	session.confirm(session.preview(&"pas", at("D7")))
	session.end_turn()
	_corrupt(session.store.main_path(), "{ \"version\": 1, tronqué")
	var other: Session = Session.new(SaveStore.new(session.store.folder))
	equal(other.resume(), SaveStore.BACKUP, "copie de secours utilisée")
	equal(other.state.hero().cell, at("D7"), "dernier état valide")
	other.save()
	equal(_reload(other).state.hero().cell, at("D7"), "principal réparé")
	check(FileAccess.file_exists(session.store.backup_path()), "secours conservé")


func test_coupure_pendant_le_remplacement() -> void:
	var session: Session = fresh_session("coupure")
	session.end_turn()
	DirAccess.rename_absolute(session.store.main_path(), session.store.temp_path())
	var other: Session = Session.new(SaveStore.new(session.store.folder))
	equal(other.resume(), SaveStore.BACKUP, "fichier temporaire récupéré")
	equal(other.state.turn, 2, "état le plus récent")


func test_tout_est_irrecuperable() -> void:
	var session: Session = fresh_session("perdu")
	session.save()
	_corrupt(session.store.main_path(), "")
	_corrupt(session.store.backup_path(), "[]")
	var other: Session = Session.new(SaveStore.new(session.store.folder))
	equal(other.resume(), SaveStore.BROKEN, "statut")
	equal(other.state, null, "aucun état inventé")
	other.start(Scenarios.LEARNING)
	equal(_reload(other).state.hero().hp, 54, "nouvelle partie possible")


func test_donnees_incoherentes_refusees() -> void:
	var good: Dictionary = Scenarios.build(Scenarios.REINFORCED).to_dict()
	check(CombatState.from_dict(good) != null, "référence valide")
	var edits: Dictionary = {
		"PV au-dessus du maximum": func(d: Dictionary) -> void: d["units"][0]["hp"] = 99,
		"PA négatifs": func(d: Dictionary) -> void: d["ap"] = -1,
		"deux unités sur une case": func(d: Dictionary) -> void: d["units"][1]["cell"] = [3, 7],
		"unité hors grille": func(d: Dictionary) -> void: d["units"][1]["cell"] = [9, 9],
		"identifiant double": func(d: Dictionary) -> void: d["units"][1]["id"] = 0,
		"terrain inconnu": func(d: Dictionary) -> void: d["terrain"][0]["kind"] = "lave",
		"phase incohérente": func(d: Dictionary) -> void: d["phase"] = "victoire",
		"clé absente": func(d: Dictionary) -> void: d.erase("turn"),
		"connaissance hors bornes": func(d: Dictionary) -> void: d["knowledge"]["four"] = 7,
		"tour non numérique": func(d: Dictionary) -> void: d["turn"] = "deux",
	}
	for title: String in edits:
		var bad: Dictionary = good.duplicate(true)
		(edits[title] as Callable).call(bad)
		equal(CombatState.from_dict(bad), null, title)


func test_version_inconnue_refusee() -> void:
	var session: Session = fresh_session("version")
	var body: String = FileAccess.get_file_as_string(session.store.main_path())
	_corrupt(session.store.main_path(), body.replace("\"version\": 5", "\"version\": 6"))
	equal(session.store.read()["status"], SaveStore.BROKEN, "version future non interprétée")


func test_guide_sauvegarde() -> void:
	var session: Session = fresh_session("guide")
	check(session.move_locked(), "déplacement verrouillé au départ")
	session.note_preview(&"onde")
	var other: Session = _reload(session)
	check(other.guide["onde"] and not other.guide["braise"], "progression reprise")
	check(other.note_preview(&"braise"), "second sort : déblocage signalé")
	check(not other.move_locked(), "déplacement libre")


func test_reglages_memorises() -> void:
	var folder: String = fresh_folder("reglages")
	var settings: Settings = Settings.new(folder)
	check(not settings.muted and settings.music_on, "valeurs de départ")
	settings.muted = true
	settings.sfx_volume = 0.35
	settings.reduced_motion = true
	settings.save()
	var again: Settings = Settings.new(folder)
	check(again.muted and again.reduced_motion, "mode muet et animations réduites")
	check(is_equal_approx(again.sfx_volume, 0.35), "volume")


func test_scenarios_et_variantes() -> void:
	var session: Session = fresh_session("variantes", Scenarios.REINFORCED, 4)
	equal(session.state.unit(2).cell, at("B6"), "Cloche en B6")
	equal(session.state.unit(3).cell, at("F2"), "Encensoir en F2")
	session.end_turn()
	session.restart()
	equal(session.state.turn, 1, "combat relancé")
	equal(session.state.ap_max, 4, "variante 4 PA conservée")
