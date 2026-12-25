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
## Case marquée par le Héron, ou centre de la croix du Gardien. INVALID sans marque.
var mark: Vector2i = IsoGrid.INVALID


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
	}
