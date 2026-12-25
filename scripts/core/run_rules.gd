extends RefCounted
## Seules transitions possibles d'une run. Chacune vérifie la phase puis la change :
## un second appel identique est refusé, donc rien ne peut être reçu deux fois.

const CombatState := preload("res://scripts/core/combat_state.gd")
const Dungeons := preload("res://scripts/core/dungeons.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")


static func begin(seed: int, tree_hp: int = 0, tree_wave: int = 0) -> RunState:
	var r: RunState = RunState.new()
	r.seed = seed
	r.tree_hp = maxi(0, tree_hp)
	r.tree_wave = maxi(0, tree_wave)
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
			return RunState.ROOM_CHOICES
		RunState.EXIT_BONUS:
			return RunState.EXIT_CHOICES
	return []


## Attribue le bonus et avance dans le même geste.
static func choose_bonus(r: RunState, key: String) -> bool:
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
	r.combat = Dungeons.build(r.place(), r.room, r.order, r.seed, r.knowledge_level)
	var hero: CombatState.UnitState = r.combat.hero()
	hero.hp_max = r.hp_max()
	hero.hp = r.hp
	r.combat.bonus = r.active_bonus()
	r.phase = RunState.COMBAT
