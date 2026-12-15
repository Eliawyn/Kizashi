class_name SpellData
extends Resource
## A spell and its linked passive, as one data file (data/spells/*.tres).
## Add a spell by creating a new file in the editor: no code change needed
## as long as it uses an existing effect.

enum Role { ATTACK, AREA, PLACEMENT }
enum Effect { DAMAGE, PUSH }

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var role := Role.ATTACK
## "fire" or "water" from milestone 4; empty means no element.
@export var element: StringName = &""

@export_group("Cost and conditions")
@export var mana_cost := 2
## Turns before the spell can be cast again: 0 = as often as mana allows,
## 1 = once per turn, 2 = every other turn.
@export var cooldown := 0
## First turn of the fight the spell can be cast.
@export var available_from_turn := 1

@export_group("Targeting")
## Grid distance (in steps, no diagonals) from the caster to the target.
@export var min_range := 1
@export var max_range := 3
## Cells hit, as offsets from the target cell. (0, 0) alone = single target.
@export var area: Array[Vector2i] = [Vector2i.ZERO]
## The target cell must hold a unit (for pushes).
@export var needs_unit_target := false
## Whether the caster is hurt when standing in the spell's own area.
@export var hits_caster := false

@export_group("Effect")
@export var effect := Effect.DAMAGE
@export var damage := 0
@export var push_distance := 0
## Damage taken by a pushed unit that hits a wall, obstacle or unit.
@export var collision_damage := 0

@export_group("Passive")
## The passive is part of the same block: equipped together, lost together.
## Its rules arrive in milestone 4; for now it is only shown.
@export var passive_name := ""
@export_multiline var passive_description := ""
