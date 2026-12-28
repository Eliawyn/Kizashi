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
@export var wave_range: int = 4
@export var wave_push: int = 1

@export_group("Rafale")
@export var gust_cost: int = 1
@export var gust_range: int = 3
@export var gust_push: int = 1

@export_group("Grappin")
@export var hook_cost: int = 2
@export var hook_damage: int = 3
@export var hook_range: int = 6
@export var hook_min_range: int = 2
@export var hook_pull: int = 3

@export_group("Collision")
@export var push_collision: int = 2
@export var gust_collision: int = 1
@export var collateral_per_cell: int = 1

@export_group("Bec de braise")
@export var beak_hp: int = 7
@export var beak_mp: int = 2
@export var beak_damage: int = 3
@export var beak_heavy_damage: int = 5
@export var beak_range: int = 6
@export var beak_heavy_cooldown: int = 3
@export var beak_res_phys: int = 0
@export var beak_res_mag: int = 0

@export_group("Cloche-bélier")
@export var bell_hp: int = 10
@export var bell_mp: int = 2
@export var bell_damage: int = 3
@export var bell_range: int = 3
@export var bell_charge_walk: int = 1
@export var bell_charge_cooldown: int = 2
@export var bell_res_phys: int = 0
@export var bell_res_mag: int = 0

@export_group("Encensoir")
@export var censer_hp: int = 6
@export var censer_mp: int = 2
@export var censer_heal: int = 2
@export var censer_range: int = 4
@export var censer_damage: int = 2
@export var censer_incense_damage: int = 2
@export var censer_incense_range: int = 3
@export var censer_incense_cooldown: int = 2
@export var censer_res_phys: int = 0
@export var censer_res_mag: int = 0

@export_group("Crabe plié")
@export var crab_hp: int = 10
@export var crab_mp: int = 2
@export var crab_damage: int = 2
@export var crab_push: int = 1
@export var crab_heavy_push: int = 2
@export var crab_heavy_cooldown: int = 2
@export var crab_res_phys: int = 0
@export var crab_res_mag: int = 0

@export_group("Héron d'encre")
@export var heron_hp: int = 7
@export var heron_mp: int = 2
@export var heron_damage: int = 5
@export var heron_fan_damage: int = 3
@export var heron_cross_damage: int = 3
@export var heron_range: int = 5
@export var heron_cross_cooldown: int = 3
@export var heron_res_phys: int = 0
@export var heron_res_mag: int = 0

@export_group("Lotus flottant")
@export var lotus_hp: int = 6
@export var lotus_mp: int = 2
@export var lotus_shield: int = 2
@export var lotus_strong_shield: int = 4
@export var lotus_strong_cooldown: int = 3
@export var lotus_range: int = 3
@export var lotus_damage: int = 2
@export var lotus_res_phys: int = 0
@export var lotus_res_mag: int = 0

@export_group("Gardien du seuil")
@export var guardian_hp: int = 16
@export var guardian_mp: int = 0
@export var guardian_damage: int = 4
@export var guardian_ring_damage: int = 3
@export var guardian_fissure_damage: int = 5
@export var guardian_phase_hp: int = 8
@export var guardian_secondary_damage: int = 2
@export var guardian_arm: int = 1
@export var guardian_res_phys: int = 0
@export var guardian_res_mag: int = 0

@export_group("Bonus")
@export var bonus_ember_damage: int = 1
@export var bonus_wave_range: int = 1
@export var bonus_gust_range: int = 2
@export var bonus_hook_damage: int = 1
@export var bonus_hero_hp: int = 2
@export var bonus_heal: int = 2
@export var bonus_staff_damage: int = 1
@export var bonus_room_shield: int = 1

@export_group("Connaissance")
@export var knowledge_encounters: int = 1
@export var knowledge_victories: int = 3

@export_group("Progression")
@export var point_per_dungeon: int = 1
@export var node_cost: int = 1
@export var node_hero_hp: int = 2
@export var node_wave_range: int = 1
@export var talent_budget: int = 8


func unit_sheet(kind: StringName) -> Dictionary:
	match kind:
		&"heroine":
			return {"hp": hero_hp, "phys": hero_res_phys, "mag": hero_res_mag, "mp": 0}
		&"bec":
			return {"hp": beak_hp, "phys": beak_res_phys, "mag": beak_res_mag, "mp": beak_mp}
		&"cloche":
			return {"hp": bell_hp, "phys": bell_res_phys, "mag": bell_res_mag, "mp": bell_mp}
		&"encensoir":
			return {"hp": censer_hp, "phys": censer_res_phys, "mag": censer_res_mag, "mp": censer_mp}
		&"crabe":
			return {"hp": crab_hp, "phys": crab_res_phys, "mag": crab_res_mag, "mp": crab_mp}
		&"heron":
			return {"hp": heron_hp, "phys": heron_res_phys, "mag": heron_res_mag, "mp": heron_mp}
		&"lotus":
			return {"hp": lotus_hp, "phys": lotus_res_phys, "mag": lotus_res_mag, "mp": lotus_mp}
		&"gardien":
			return {"hp": guardian_hp, "phys": guardian_res_phys, "mag": guardian_res_mag, "mp": guardian_mp}
	return {"hp": 1, "phys": 0, "mag": 0, "mp": 0}


func bonus_value(key: String) -> int:
	match key:
		"ember_damage":
			return bonus_ember_damage
		"wave_range":
			return bonus_wave_range
		"gust_range":
			return bonus_gust_range
		"hook_damage":
			return bonus_hook_damage
		"staff_damage", "staff_focus":
			return bonus_staff_damage
		"room_shield":
			return bonus_room_shield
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
		&"rafale":
			return gust_cost
		&"grappin":
			return hook_cost
	return 0


func skill_range(skill: StringName) -> int:
	match skill:
		&"braise":
			return ember_range
		&"onde":
			return wave_range
		&"rafale":
			return gust_range
		&"grappin":
			return hook_range
	return 1


func skill_damage(skill: StringName) -> int:
	match skill:
		&"baton":
			return staff_damage
		&"braise":
			return ember_damage
		&"onde":
			return wave_damage
		&"grappin":
			return hook_damage
	return 0
