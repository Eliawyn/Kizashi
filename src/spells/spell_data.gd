class_name SpellData
extends Resource
## A spell and its linked passive, as one data file (data/spells/*.tres).
## Add a spell by creating a new file in the editor: no code change needed
## as long as it uses an existing effect.

enum Role { ATTACK, AREA, PLACEMENT }
## DAMAGE hits the area, PUSH slides the unit on the target, JUMP moves
## the caster onto an empty target tile (any ground is left where they
## stood).
enum Effect { DAMAGE, PUSH, JUMP }

const FIRE := &"fire"
const WATER := &"water"

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var role := Role.ATTACK
## Reward tier: offered after winning fight `tier` (1 = first fight).
## 0 = a starting spell, never offered.
@export var tier := 0
## &"fire" or &"water"; empty means no element. A fire spell hitting a
## puddle, or a water spell hitting a fire tile, turns that tile into steam.
@export var element: StringName = &""

@export_group("Cost and conditions")
@export var mana_cost := 2
## Turns before the spell can be cast again: 0 = as often as mana allows,
## 1 = once per turn, 2 = every other turn.
@export var cooldown := 0
## First turn of the fight the spell can be cast.
@export var available_from_turn := 1
## The unit on the target tile must have this status (e.g. &"burn").
## Empty = no condition.
@export var requires_target_status: StringName = &""

## Ultimate only: elements to cast during the fight to unlock it, one pip
## each, in any order (e.g. [&"fire", &"water"]).
@export var charge: Array[StringName] = []

@export_group("Targeting")
## Grid distance (in steps, no diagonals) from the caster to the target.
## Steam between the caster and the target blocks the line of sight.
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
## Status put on every unit hit (e.g. &"burn"), for `status_turns` turns.
@export var applies_status: StringName = &""
@export var status_turns := 0
## Removes the required target status after hitting (e.g. Scald puts out
## the burn).
@export var consumes_target_status := false
## Tile left on every cell of the area (except under the caster):
## &"fire" or &"water" (a puddle). Empty = nothing left.
@export var leaves_ground: StringName = &""
@export var ground_turns := 3

@export_group("Passive")
## The passive is part of the same block: equipped together, lost together.
@export var passive_name := ""
@export_multiline var passive_description := ""
## Damage the player takes is reduced by this much...
@export var passive_armor := 0
## ...only while standing next to the enemy, when set (melee guard).
@export var passive_armor_needs_contact := false
## Extra damage the player takes from every hit (ranged spells: the price
## of keeping your distance).
@export var passive_fragility := 0


func is_melee() -> bool:
	return max_range <= 1


## "R1" or "R2-4", for small labels.
func range_text() -> String:
	if min_range == max_range:
		return "R%d" % max_range
	return "R%d-%d" % [min_range, max_range]
