extends RefCounted
## Textes du panneau. Toute information sur une intention vient d'IntentPresenter.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")
const EnemyAction := preload("res://scripts/core/enemy_action.gd")
const Forecast := preload("res://scripts/core/forecast.gd")
const Intent := preload("res://scripts/core/intent_presenter.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const Preview := preload("res://scripts/game/preview.gd")
const Rules := preload("res://scripts/core/combat_rules.gd")


static func _entry(title: String, lines: Array[String]) -> Dictionary:
	return {"title": title, "body": "\n".join(lines)}


static func idle(s: CombatState, f: Forecast) -> Dictionary:
	var hp: int = Intent.predicted_hero_hp(f, s)
	var title: String = "Que préparent-ils ?"
	if hp >= 0:
		title = "Si tu finis ton tour : %s" % _outcome(s.hero().hp, hp)
	return _entry(title, ["Choisis une action, ou touche un ennemi pour l'inspecter."])


static func _outcome(now: int, later: int) -> String:
	if later <= 0:
		return "tu tombes"
	if later < now:
		return "%d → %d PV" % [now, later]
	return "aucun dégât"


static func guide(seen_wave: bool, seen_ember: bool) -> Dictionary:
	var steps: Array[String] = []
	if not seen_wave:
		steps.append("Onde en D5")
	if not seen_ember:
		steps.append("Braise en D2")
	return _entry("Le Bec va tirer. Compare tes sorts.", [
		"À essayer : %s. Rien n'est payé avant Confirmer." % " puis ".join(steps)])


static func choose(skill: StringName, count: int) -> Dictionary:
	var hint: String = ""
	match skill:
		CombatCommand.MOVE:
			hint = "1 PA par case, sans traverser unité ni rocher."
		CombatCommand.STAFF:
			hint = "Frappe un ennemi adjacent."
		CombatCommand.EMBER:
			hint = "Ligne droite. Blesse un ennemi ou pose du feu."
		CombatCommand.WAVE:
			hint = "Ligne droite. Blesse et repousse, ou pose de l'eau."
		CombatCommand.GUST:
			hint = "Décale un ennemi de côté, ou dissipe une vapeur."
		CombatCommand.HOOK:
			hint = "Attire un ennemi et inflige 3 dégâts."
	var lines: Array[String] = [hint, "Touche une dalle cernée de bleu." if count > 0 else "Aucune cible possible d'ici."]
	return _entry("%s : choisis une dalle" % CombatCommand.label(skill), lines)


static func refused(skill: StringName, cell: Vector2i, reason: String) -> Dictionary:
	return _entry("%s · %s impossible" % [CombatCommand.label(skill), IsoGrid.cell_name(cell)],
		[reason, "Choisis une autre dalle, ou annule."])


static func unavailable(skill: StringName, reason: String) -> Dictionary:
	return _entry("%s indisponible" % CombatCommand.label(skill), [reason])


static func preview(s: CombatState, p: Preview) -> Dictionary:
	var target: UnitState = s.unit_at(p.command.cell)
	var place: String = IsoGrid.cell_name(p.command.cell)
	var where: String = place
	if target != null:
		where = "%s, %s" % [target.display_name(), place]
	elif p.command.skill != CombatCommand.MOVE and s.terrain.has(p.command.cell):
		where = "%s, %s" % [ground_name(s.terrain[p.command.cell]), place]
	var lines: Array[String] = []
	lines.append_array(_direct_effects(s, p))
	if p.state_after.phase == CombatState.VICTORY:
		lines.append("Dernier ennemi vaincu : victoire.")
	else:
		var changes: Array[String] = Intent.visible_changes(p.before, p.after, p.state_after)
		if not changes.is_empty():
			lines.append(". ".join(changes) + ".")
		var hp: int = Intent.predicted_hero_hp(p.after, p.state_after)
		lines.append("Après le tour ennemi : %s." % (_outcome(s.hero().hp, hp) if hp >= 0 else "non révélé"))
	return _entry("%s → %s · %d PA" % [CombatCommand.label(p.command.skill), where, p.cost], lines)


static func _direct_effects(s: CombatState, p: Preview) -> Array[String]:
	var lines: Array[String] = []
	for event: Dictionary in p.events:
		match event["type"]:
			&"ground":
				if event["kind"] == &"":
					lines.append("Vapeur dissipée en %s." % IsoGrid.cell_name(event["cell"]))
				elif event["kind"] == CombatState.STEAM:
					lines.append("Feu + eau : la vapeur coupe la vue.")
				else:
					lines.append("%s en %s." % ["Feu posé" if event["kind"] == CombatState.FIRE else "Eau posée", IsoGrid.cell_name(event["cell"])])
			&"damage":
				var u: UnitState = s.unit(event["unit"])
				lines.append("%s : %d → %d PV." % [u.display_name(), u.hp, event["hp"]])
			&"push":
				var moved: UnitState = s.unit(event["unit"])
				if moved != null:
					lines.append("%s arrive en %s." % [moved.display_name(), IsoGrid.cell_name(event["cell"])])
			&"impact":
				var hit: UnitState = s.unit(event["unit"])
				if hit != null:
					lines.append("Collision sur %s : %d." % [hit.display_name(), int(event["amount"])])
			&"status":
				var marked: UnitState = s.unit(event["unit"])
				if marked != null:
					lines.append("%s : %s %d, %d activation%s." % [marked.display_name(),
						str(event["kind"]), int(event["power"]), int(event["left"]),
						"" if int(event["left"]) == 1 else "s"])
			&"armor":
				lines.append("Armure %d." % int(event["value"]))
			&"heal":
				lines.append("Soin %d, %d PV." % [int(event["amount"]), int(event["hp"])])
			&"tree_grow":
				lines.append("Arbre en %s, %d PV." % [IsoGrid.cell_name(event["cell"]), int(event["hp"])])
			&"tree":
				lines.append("Arbre en %s : %d PV." % [IsoGrid.cell_name(event["cell"]), int(event["hp"])])
			&"tree_fall":
				lines.append("Arbre détruit en %s." % IsoGrid.cell_name(event["cell"]))
			&"tree_refuse":
				lines.append("Arbre refusé en %s : %s." % [IsoGrid.cell_name(event["cell"]), str(event["reason"])])
	if lines.is_empty() and p.command.skill in CombatCommand.SPELLS:
		lines.append("Aucun effet au sol : l'élément est déjà là.")
	return lines


static func inspect(s: CombatState, id: int, f: Forecast) -> Dictionary:
	var u: UnitState = s.unit(id)
	var title: String = "%s, %s · %d/%d PV" % [u.display_name(), IsoGrid.cell_name(u.cell), u.hp, u.hp_max]
	var armor: String = "Résistances : physique %d, magique %d." % [u.res_phys, u.res_mag]
	if u.team == UnitState.TEAM_HERO:
		var lines_hero: Array[String] = [armor, "%d PA sur %d ce tour-ci." % [s.ap, s.ap_max]]
		if u.shield > 0:
			lines_hero.append("Bouclier %d." % u.shield)
		if u.armor > 0:
			lines_hero.append("Armure %d." % u.armor)
		lines_hero.append_array(_status_lines(u))
		if u.freeze_left > 0:
			lines_hero.append("Gel : le premier Pas payant coûte 1 PA de plus.")
		var bonus: String = _bonus_text(s)
		if bonus != "":
			lines_hero.append(bonus)
		return _entry(title, lines_hero)
	var action: EnemyAction = f.action_of(id)
	var level: int = s.knowledge_of(u.family)
	var lines: Array[String] = []
	if action != null:
		lines.append(Intent.present(action, level)["long"])
	var habits: String = Intent.habits(u, level)
	if habits != "":
		lines.append(habits)
	if u.shield > 0:
		lines.append("Bouclier %d." % u.shield)
	lines.append_array(_status_lines(u))
	if s.is_sealed(u):
		lines.append(Rules.seal_reason(s))
	lines.append(armor)
	return _entry(title, lines)


static func _status_lines(u: UnitState) -> Array[String]:
	var lines: Array[String] = []
	if u.poison_left > 0:
		lines.append("Poison %d, %d activation%s, prochaine pulsation %d." % [
			u.poison, u.poison_left, "" if u.poison_left == 1 else "s", u.poison])
	if u.burn_left > 0:
		lines.append("Brûlure %d, %d activation%s, prochaine pulsation %d." % [
			u.burn, u.burn_left, "" if u.burn_left == 1 else "s", u.burn])
	if u.freeze_left > 0:
		lines.append("Gel %d, %d activation%s, prochaine pulsation %d." % [
			u.freeze, u.freeze_left, "" if u.freeze_left == 1 else "s", u.freeze])
	return lines


static func _bonus_text(s: CombatState) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if s.bonus_of("ember_damage") > 0:
		parts.append("Braise +%d" % s.bonus_of("ember_damage"))
	if s.bonus_of("wave_range") > 0:
		parts.append("Onde +%d portée" % s.bonus_of("wave_range"))
	if s.bonus_of("gust_range") > 0:
		parts.append("Rafale +%d portée" % s.bonus_of("gust_range"))
	if s.bonus_of("hook_damage") > 0:
		parts.append("Grappin +%d" % s.bonus_of("hook_damage"))
	if s.bonus_of("staff_focus") + s.bonus_of("staff_damage") > 0:
		parts.append("Premier Bâton +%d" % (s.bonus_of("staff_focus") + s.bonus_of("staff_damage")))
	if s.bonus_of("room_shield") > 0:
		parts.append("Garde de salle")
	return "Bonus : %s." % ", ".join(parts) if not parts.is_empty() else ""


static func tile(s: CombatState, cell: Vector2i) -> Dictionary:
	var name: String = "Dalle nue"
	var note: String = "Libre : on peut y marcher."
	if s.obstacles.has(cell):
		name = "Rocher"
		note = "Bloque la marche et la vue."
	elif s.terrain.has(cell):
		name = ground_name(s.terrain[cell])
		match s.terrain[cell]:
			CombatState.FIRE:
				note = "Sans danger. L'eau le change en vapeur."
			CombatState.WATER:
				note = "Sans danger. Le feu la change en vapeur."
			CombatState.STEAM:
				note = "Coupe la vue, laisse marcher. Se dissipe après le tour ennemi."
	return _entry("%s · %s" % [name, IsoGrid.cell_name(cell)], [note])


static func ground_name(kind: StringName) -> String:
	match kind:
		CombatState.FIRE:
			return "Sol ardent"
		CombatState.WATER:
			return "Flaque"
		CombatState.STEAM:
			return "Vapeur"
	return "Dalle nue"


## Récit de ce que tout le monde vient de voir. `before` donne les noms des unités disparues.
static func recap(events: Array[Dictionary], before: CombatState) -> String:
	var parts: Array[String] = []
	var lost: int = 0
	for event: Dictionary in events:
		if not event.has("unit"):
			continue
		# Une vague apparaît après la phase : elle n'est pas encore dans l'état d'avant.
		if before.unit(int(event["unit"])) == null:
			if event["type"] == &"spawn":
				parts.append("Une vague arrive")
			continue
		var name: String = before.short_name(event["unit"])
		match event["type"]:
			&"shot":
				parts.append("%s tire" % name)
			&"move":
				var path: Array[Vector2i] = event["path"]
				parts.append("%s %s en %s" % [name, "charge" if event["charge"] else "avance", IsoGrid.cell_name(path[-1])])
			&"heal":
				parts.append("%s reprend %d PV" % [name, event["amount"]])
			&"push":
				parts.append("%s est repoussée en %s" % [name, IsoGrid.cell_name(event["cell"])])
			&"mark":
				parts.append("%s marque le sol" % name)
			&"shield":
				if int(event["value"]) > 0:
					parts.append("%s reçoit un bouclier" % name)
			&"spawn":
				pass
			&"seal":
				parts.append("Un sceau se brise")
			&"wait":
				parts.append("%s attend" % name)
			&"damage":
				if event["unit"] == CombatState.HERO_ID:
					lost += int(event["amount"])
	for event: Dictionary in events:
		if event.get("type") == &"wave_wait":
			parts.append("La vague attend une case libre")
	var tail: String = "Aucun dégât reçu." if lost == 0 else "Tu perds %d PV." % lost
	return "%s. %s" % [", ".join(parts), tail] if not parts.is_empty() else tail
