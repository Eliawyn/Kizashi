extends "res://scripts/ui/pages/feuille.gd"
## Choix d'un bonus, avec l'avant, l'après et la durée.

signal chosen(key: String)

const RunState := preload("res://scripts/core/run_state.gd")
const RunRules := preload("res://scripts/core/run_rules.gd")
const Dungeons := preload("res://scripts/core/dungeons.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")


func show_choice(run: RunState) -> void:
	clear()
	dress(&"paper")
	var room: bool = run.phase == RunState.ROOM_BONUS
	title("Bonus de salle" if room else "Bonus de sortie")
	var place: String = Dungeons.TITLES[run.place()]
	note("Jusqu'à la fin du %s." % place if room else "Jusqu'à la fin de la run.")
	if room:
		for key: String in RunRules.choices(run):
			_room_offer(run, key)
		_cast_preview()
	else:
		_offer("hero_hp", "Souffle", "PV maximum %d → %d, soin de %d" % [
			run.hp_max(), run.hp_max() + regles.bonus_hero_hp, regles.bonus_heal], "")
		var focused: bool = run.bonuses.any(func(b: Dictionary) -> bool: return b["key"] in ["staff_focus", "staff_damage"])
		if focused:
			_offer("room_shield", "Garde", "+3 bouclier au début de chaque salle, jusqu'au premier tour ennemi", "")
		else:
			_offer("staff_focus", "Bâton", "Premier coup du tour : %d → %d" % [
				regles.staff_damage, regles.staff_damage + regles.bonus_staff_damage],
				"shared/spell_baton.png")
	show()


func _room_offer(run: RunState, key: String) -> void:
	match key:
		"ember_damage":
			_offer(key, "Braise", "Dégâts %d → %d" % [
				regles.ember_damage, regles.ember_damage + regles.bonus_ember_damage],
				CombatCommand.stamp(&"braise"))
		"wave_range":
			var wave_now: int = regles.wave_range + run.tree_wave
			_offer(key, "Onde", "Portée %d → %d" % [
				wave_now, wave_now + regles.bonus_wave_range],
				CombatCommand.stamp(&"onde"))
		"gust_range":
			_offer(key, "Rafale", "Portée %d → %d" % [
				regles.gust_range, regles.gust_range + regles.bonus_gust_range],
				CombatCommand.stamp(&"rafale"))
		"hook_damage":
			_offer(key, "Grappin", "Dégâts %d → %d" % [
				regles.hook_damage, regles.hook_damage + regles.bonus_hook_damage],
				CombatCommand.stamp(&"grappin"))
		"menhir_damage":
			_offer(key, "Menhir", "Dégâts %d → %d" % [
				regles.menhir_damage, regles.menhir_damage + regles.bonus_spell_damage],
				CombatCommand.stamp(&"menhir"))
		"rubble_damage":
			_offer(key, "Éboulis", "Dégâts %d/%d → %d/%d" % [
				regles.rubble_damage, regles.rubble_arm,
				regles.rubble_damage + regles.bonus_spell_damage,
				regles.rubble_arm + regles.bonus_spell_damage],
				CombatCommand.stamp(&"eboulis"))
		"blaze_damage":
			_offer(key, "Brasier", "Dégâts %d/%d → %d/%d" % [
				regles.blaze_damage, regles.blaze_side,
				regles.blaze_damage + regles.bonus_spell_damage,
				regles.blaze_side + regles.bonus_spell_damage],
				CombatCommand.stamp(&"brasier"))
		"frost_damage":
			_offer(key, "Givre", "Dégâts %d → %d" % [
				regles.frost_damage, regles.frost_damage + regles.bonus_spell_damage],
				CombatCommand.stamp(&"givre"))
		"rain_range":
			_offer(key, "Averse", "Portée %d → %d" % [
				regles.rain_range, regles.rain_range + regles.bonus_rain_range],
				CombatCommand.stamp(&"averse"))
		"spores_turns":
			_offer(key, "Spores", "Poison %d → %d activations" % [
				regles.poison_turns, regles.poison_turns + regles.bonus_spores_turns],
				CombatCommand.stamp(&"spores"))


func _offer(key: String, name: String, detail: String, stamp: String) -> void:
	if stamp != "" and Art.exists(stamp):
		picture(stamp, 88.0)
	note(detail)
	button(name, true).pressed.connect(chosen.emit.bind(key))


func _cast_preview() -> void:
	if not Art.exists("reward/caster.png"):
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.custom_minimum_size = Vector2(0, 110)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	var caster: TextureRect = Art.picture("reward/caster.png", 110.0)
	caster.custom_minimum_size = Vector2(120, 110)
	caster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caster)
	var shot: TextureRect = Art.picture("reward/projectile.png", 56.0)
	shot.custom_minimum_size = Vector2(72, 56)
	shot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(shot)
	var wave: TextureRect = Art.picture("reward/wave.png", 56.0)
	wave.custom_minimum_size = Vector2(72, 56)
	wave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(wave)
