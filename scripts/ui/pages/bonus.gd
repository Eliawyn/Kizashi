extends "res://scripts/ui/pages/feuille.gd"
## Choix d'un bonus, avec l'avant, l'après et la durée.

signal chosen(key: String)

const RunState := preload("res://scripts/core/run_state.gd")
const Dungeons := preload("res://scripts/core/dungeons.gd")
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
		if &"braise" in run.spells:
			_offer("ember_damage", "Braise", "Dégâts %d → %d" % [
				regles.ember_damage, regles.ember_damage + regles.bonus_ember_damage],
				"shared/spell_braise.png")
		if &"onde" in run.spells:
			var wave_now: int = regles.wave_range + run.tree_wave
			_offer("wave_range", "Onde", "Portée %d → %d" % [
				wave_now, wave_now + regles.bonus_wave_range],
				"shared/spell_onde.png")
		if &"rafale" in run.spells:
			_offer("gust_range", "Rafale", "Portée %d → %d" % [
				regles.gust_range, regles.gust_range + regles.bonus_gust_range],
				"shared/spell_rafale.png")
		if &"grappin" in run.spells:
			_offer("hook_damage", "Grappin", "Dégâts %d → %d" % [
				regles.hook_damage, regles.hook_damage + regles.bonus_hook_damage],
				"shared/spell_grappin.png")
		_cast_preview()
	else:
		_offer("hero_hp", "Souffle", "PV maximum %d → %d, soin de %d" % [
			run.hp_max(), run.hp_max() + regles.bonus_hero_hp, regles.bonus_heal], "")
		var focused: bool = run.bonuses.any(func(b: Dictionary) -> bool: return b["key"] in ["staff_focus", "staff_damage"])
		if focused:
			_offer("room_shield", "Garde", "+1 bouclier au début de chaque salle, jusqu'au premier tour ennemi", "")
		else:
			_offer("staff_focus", "Bâton", "Premier coup du tour : %d → %d" % [
				regles.staff_damage, regles.staff_damage + regles.bonus_staff_damage],
				"shared/spell_baton.png")
	show()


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
