extends RefCounted
## Seules transitions possibles d'une run. Chacune vérifie la phase puis la change :
## un second appel identique est refusé, donc rien ne peut être reçu deux fois.

const CombatState := preload("res://scripts/core/combat_state.gd")
const Dungeons := preload("res://scripts/core/dungeons.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")


static func begin(seed: int, tree_hp: int = 0, tree_wave: int = 0, talents: Dictionary = {}) -> RunState:
	var r: RunState = RunState.new()
	r.seed = seed
	r.tree_hp = maxi(0, tree_hp)
	r.tree_wave = maxi(0, tree_wave)
	r.talent_bonus = talents.duplicate()
	r.hp = r.hp_max()
	return r


## Fixe l'ordre des donjons. Possible une seule fois, avant le premier.
static func choose_order(r: RunState, first: StringName) -> bool:
	if r.phase != RunState.HUB or not r.order.is_empty() or not first in Dungeons.CHOICES:
		return false
	r.order.append(first)
	for id: StringName in Dungeons.CHOICES:
		if id != first:
			r.order.append(id)
	return true


## Quitte le hub pour la première salle de l'étape en cours.
static func enter(r: RunState) -> bool:
	if r.phase != RunState.HUB or r.order.is_empty():
		return false
	r.room = 0
	_open_room(r)
	return true


## Enregistre un combat terminé et passe à la suite.
static func finish_combat(r: RunState) -> bool:
	if r.phase != RunState.COMBAT or not r.combat.is_over():
		return false
	var won: bool = r.combat.phase == CombatState.VICTORY
	r.hp = r.combat.hero().hp
	if won and int(r.talent_bonus.get("v3", 0)) > 0 and not r.v3_used:
		r.hp = mini(r.hp_max(), r.hp + 6)
		r.v3_used = true
	if r.combat.flag("v5") > 0:
		r.v5_used = true
	r.results.append({"stage": r.stage, "room": r.room, "turns": r.combat.turn, "hp": r.hp, "won": won})
	r.combat = null
	if not won or r.stage == 2:
		r.phase = RunState.REPORT
	elif r.room + 1 < Dungeons.room_count(r.place()):
		r.phase = RunState.ROOM_BONUS
	else:
		r.phase = RunState.EXIT_BONUS
	return true


static func choices(r: RunState) -> Array[String]:
	match r.phase:
		RunState.ROOM_BONUS:
			var offered: Array[String] = []
			if &"braise" in r.spells:
				offered.append("ember_damage")
			if &"onde" in r.spells:
				offered.append("wave_range")
			if &"rafale" in r.spells:
				offered.append("gust_range")
			if &"grappin" in r.spells:
				offered.append("hook_damage")
			if &"menhir" in r.spells:
				offered.append("menhir_damage")
			if &"eboulis" in r.spells:
				offered.append("rubble_damage")
			if &"brasier" in r.spells:
				offered.append("blaze_damage")
			if &"givre" in r.spells:
				offered.append("frost_damage")
			if &"averse" in r.spells:
				offered.append("rain_range")
			if &"spores" in r.spells:
				offered.append("spores_turns")
			return offered
		RunState.EXIT_BONUS:
			var exit: Array[String] = ["hero_hp"]
			if r.bonuses.any(func(b: Dictionary) -> bool: return b["key"] in ["staff_focus", "staff_damage"]):
				exit.append("room_shield")
			else:
				exit.append("staff_focus")
			return exit
	return []


static func choose_spells(r: RunState, first: StringName, second: StringName, third: StringName = &"") -> bool:
	if r.phase != RunState.HUB or first == second:
		return false
	if not first in RunState.SPELL_CHOICES or not second in RunState.SPELL_CHOICES:
		return false
	r.spells = [first, second]
	if third != &"" and third in RunState.SPELL_CHOICES and third != first and third != second \
			and int(r.talent_bonus.get("s6", 0)) > 0:
		r.spells.append(third)
	return true


## Attribue le bonus et avance dans le même geste.
static func choose_bonus(r: RunState, key: String) -> bool:
	if key == "staff_damage":
		key = "staff_focus"
	if not key in choices(r):
		return false
	var at_exit: bool = r.phase == RunState.EXIT_BONUS
	if r.has_bonus(r.stage, at_exit):
		return false
	r.bonuses.append({"key": key, "stage": r.stage, "exit": at_exit})
	if key == "hero_hp":
		r.hp = mini(r.hp_max(), r.hp + regles.bonus_heal)
	if at_exit:
		r.stage += 1
		r.room = 0
		r.phase = RunState.HUB
	else:
		r.room += 1
		_open_room(r)
	return true


static func _open_room(r: RunState) -> void:
	r.combat = Dungeons.build(r.place(), r.room, r.order, r.seed, r.knowledge_level, r.room, r.spells)
	var hero: CombatState.UnitState = r.combat.hero()
	hero.hp_max = r.hp_max()
	hero.hp = r.hp
	r.combat.bonus = r.active_bonus()
	r.combat.spells = r.spells.duplicate()
	r.combat.weapon = r.weapon
	if int(r.combat.bonus.get("room_shield", 0)) > 0:
		hero.shield = regles.bonus_room_shield
		hero.shield_from = -2
		r.combat.room_shield = true
	if int(r.combat.bonus.get("v2", 0)) > 0:
		hero.shield = maxi(hero.shield, 6)
		hero.shield_from = -2
	if r.v5_used:
		r.combat.set_flag("v5", 1)
	r.phase = RunState.COMBAT
