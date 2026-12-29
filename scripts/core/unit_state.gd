extends RefCounted
## Unité du combat, sans aucune donnée visuelle.

const UnitState := preload("res://scripts/core/unit_state.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")

const TEAM_HERO: int = 0
const TEAM_ENEMY: int = 1
const KINDS: Array[StringName] = [&"heroine", &"bec", &"cloche", &"encensoir", &"objectif",
	&"crabe", &"heron", &"lotus", &"gardien"]

var id: int = 0
var kind: StringName = &"heroine"
var team: int = TEAM_HERO
var family: StringName = &""
var cell: Vector2i = Vector2i.ZERO
var hp: int = 1
var hp_max: int = 1
var res_phys: int = 0
var res_mag: int = 0
## Dégâts encore absorbés, et identifiant du Lotus qui protège (-1 sans bouclier).
var shield: int = 0
var shield_from: int = -1
## Case marquée par le Héron, ou centre de la zone du Gardien. INVALID sans marque.
var mark: Vector2i = IsoGrid.INVALID
## slam, fan, cross ou ring. Vide sans marque.
var mark_kind: StringName = &""
## Cases déjà annoncées. Vide : on reconstruit depuis `mark`.
var mark_cells: Array[Vector2i] = []
## 1 : l'action spéciale est indisponible à cette activation.
var delay: int = 0
## Case quittée au dernier déplacement, pour éviter l'aller-retour.
var prev_cell: Vector2i = IsoGrid.INVALID
## Protections déjà posées par ce Lotus, ou bascule croix/anneau, ou marque simple/éventail.
var pattern: int = 0
## Points de mouvement de l'activation en cours.
var mp: int = 0
var mp_max: int = 0
## Recharges restantes, par identifiant de compétence.
var cooldown: Dictionary = {}
## Brûlure : puissance et activations restantes.
var burn: int = 0
var burn_left: int = 0
var poison: int = 0
var poison_left: int = 0
var freeze: int = 0
var freeze_left: int = 0
var status_source: int = -1
var status_tick: int = -1
var status_phase: StringName = &""
## Armure persistante de salle, héroïne seulement.
var armor: int = 0
## Origine d'un tir puissant annoncé. INVALID hors préparation.
var charge_from: Vector2i = IsoGrid.INVALID
## Zone secondaire du Gardien, déjà annoncée.
var extra_cells: Array[Vector2i] = []


func clone() -> UnitState:
	var copy: UnitState = UnitState.new()
	copy.id = id
	copy.kind = kind
	copy.team = team
	copy.family = family
	copy.cell = cell
	copy.hp = hp
	copy.hp_max = hp_max
	copy.res_phys = res_phys
	copy.res_mag = res_mag
	copy.shield = shield
	copy.shield_from = shield_from
	copy.mark = mark
	copy.mark_kind = mark_kind
	copy.mark_cells = mark_cells.duplicate()
	copy.delay = delay
	copy.prev_cell = prev_cell
	copy.pattern = pattern
	copy.mp = mp
	copy.mp_max = mp_max
	copy.cooldown = cooldown.duplicate()
	copy.burn = burn
	copy.burn_left = burn_left
	copy.poison = poison
	copy.poison_left = poison_left
	copy.freeze = freeze
	copy.freeze_left = freeze_left
	copy.status_source = status_source
	copy.status_tick = status_tick
	copy.status_phase = status_phase
	copy.armor = armor
	copy.charge_from = charge_from
	copy.extra_cells = extra_cells.duplicate()
	return copy


func display_name() -> String:
	match kind:
		&"heroine":
			return "Héroïne"
		&"bec":
			return "Bec de braise"
		&"cloche":
			return "Cloche-bélier"
		&"encensoir":
			return "Encensoir"
		&"crabe":
			return "Crabe plié"
		&"heron":
			return "Héron d'encre"
		&"lotus":
			return "Lotus flottant"
		&"gardien":
			return "Gardien du seuil"
	return "Objectif"


func short_name() -> String:
	return display_name().get_slice(" ", 0).get_slice("-", 0)


func to_dict() -> Dictionary:
	return {
		"id": id, "kind": String(kind), "team": team, "family": String(family),
		"cell": [cell.x, cell.y], "hp": hp, "hp_max": hp_max,
		"res_phys": res_phys, "res_mag": res_mag,
		"shield": shield, "shield_from": shield_from, "mark": [mark.x, mark.y],
		"mark_kind": String(mark_kind), "mark_cells": _cells(mark_cells),
		"delay": delay, "prev_cell": [prev_cell.x, prev_cell.y], "pattern": pattern,
		"mp": mp, "mp_max": mp_max, "cooldown": cooldown.duplicate(), "burn": burn,
		"burn_left": burn_left, "poison": poison, "poison_left": poison_left,
		"freeze": freeze, "freeze_left": freeze_left, "armor": armor,
		"status_source": status_source, "status_tick": status_tick,
		"status_phase": String(status_phase),
		"charge_from": [charge_from.x, charge_from.y], "extra_cells": _cells(extra_cells),
	}


func _cells(cells: Array[Vector2i]) -> Array:
	var list: Array = []
	for cell: Vector2i in cells:
		list.append([cell.x, cell.y])
	return list
