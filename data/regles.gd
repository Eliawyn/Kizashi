extends Resource
## Valeurs réglables du combat. Modifier data/regles.tres dans l'inspecteur.

@export_group("Tour")
@export_range(1, 9) var ap_default: int = 3
@export_range(1, 9) var ap_variant: int = 4

@export_group("Héroïne")
@export var hero_hp: int = 18
@export var hero_res_phys: int = 0
@export var hero_res_mag: int = 0
@export var move_cost: int = 1

@export_group("Bâton")
@export var staff_cost: int = 1
@export var staff_damage: int = 2

@export_group("Braise")
@export var ember_cost: int = 2
@export var ember_damage: int = 4
@export var ember_range: int = 6

@export_group("Onde")
@export var wave_cost: int = 2
@export var wave_damage: int = 2
@export var wave_range: int = 3

@export_group("Bec de braise")
@export var beak_hp: int = 6
@export var beak_damage: int = 4
@export var beak_range: int = 6
@export var beak_res_phys: int = 0
@export var beak_res_mag: int = 0

@export_group("Cloche-bélier")
@export var bell_hp: int = 8
@export var bell_damage: int = 3
@export var bell_range: int = 3
@export var bell_res_phys: int = 0
@export var bell_res_mag: int = 0

@export_group("Encensoir")
@export var censer_hp: int = 5
@export var censer_heal: int = 2
@export var censer_range: int = 4
@export var censer_damage: int = 1
@export var censer_res_phys: int = 0
@export var censer_res_mag: int = 0

@export_group("Crabe plié")
@export var crab_hp: int = 8
@export var crab_damage: int = 2
@export var crab_wall_damage: int = 1
@export var crab_res_phys: int = 0
@export var crab_res_mag: int = 0

@export_group("Héron d'encre")
@export var heron_hp: int = 6
@export var heron_damage: int = 5
@export var heron_range: int = 5
@export var heron_res_phys: int = 0
@export var heron_res_mag: int = 0

@export_group("Lotus flottant")
@export var lotus_hp: int = 5
@export var lotus_shield: int = 2
@export var lotus_range: int = 3
@export var lotus_damage: int = 1
@export var lotus_res_phys: int = 0
@export var lotus_res_mag: int = 0

@export_group("Gardien du seuil")
@export var guardian_hp: int = 12
@export var guardian_damage: int = 4
## Longueur des branches de la croix, centre exclu.
@export var guardian_arm: int = 1
@export var guardian_res_phys: int = 0
@export var guardian_res_mag: int = 0

@export_group("Bonus")
@export var bonus_ember_damage: int = 1
@export var bonus_wave_range: int = 1
@export var bonus_hero_hp: int = 2
@export var bonus_heal: int = 2
@export var bonus_staff_damage: int = 1

@export_group("Connaissance")
## Rencontres d'une famille avant le niveau 1 (type d'action).
@export var knowledge_encounters: int = 1
## Victoires contre une famille avant le niveau 2 (intention complète).
@export var knowledge_victories: int = 3

@export_group("Progression")
@export var point_per_dungeon: int = 1
@export var node_cost: int = 1
@export var node_hero_hp: int = 2
@export var node_wave_range: int = 1


## Fiche d'un type d'unité : PV et résistances de départ.
func unit_sheet(kind: StringName) -> Dictionary:
	match kind:
		&"heroine":
			return {"hp": hero_hp, "phys": hero_res_phys, "mag": hero_res_mag}
		&"bec":
			return {"hp": beak_hp, "phys": beak_res_phys, "mag": beak_res_mag}
		&"cloche":
			return {"hp": bell_hp, "phys": bell_res_phys, "mag": bell_res_mag}
		&"encensoir":
			return {"hp": censer_hp, "phys": censer_res_phys, "mag": censer_res_mag}
		&"crabe":
			return {"hp": crab_hp, "phys": crab_res_phys, "mag": crab_res_mag}
		&"heron":
			return {"hp": heron_hp, "phys": heron_res_phys, "mag": heron_res_mag}
		&"lotus":
			return {"hp": lotus_hp, "phys": lotus_res_phys, "mag": lotus_res_mag}
		&"gardien":
			return {"hp": guardian_hp, "phys": guardian_res_phys, "mag": guardian_res_mag}
	return {"hp": 1, "phys": 0, "mag": 0}


## Montant d'un bonus de combat, par clé de CombatState.BONUSES.
func bonus_value(key: String) -> int:
	match key:
		"ember_damage":
			return bonus_ember_damage
		"wave_range":
			return bonus_wave_range
		"staff_damage":
			return bonus_staff_damage
	return 0


func skill_cost(skill: StringName) -> int:
	match skill:
		&"pas":
			return move_cost
		&"baton":
			return staff_cost
		&"braise":
			return ember_cost
		&"onde":
			return wave_cost
	return 0


func skill_range(skill: StringName) -> int:
	match skill:
		&"braise":
			return ember_range
		&"onde":
			return wave_range
	return 1


func skill_damage(skill: StringName) -> int:
	match skill:
		&"baton":
			return staff_damage
		&"braise":
			return ember_damage
		&"onde":
			return wave_damage
	return 0
