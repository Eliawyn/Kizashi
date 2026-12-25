extends RefCounted
## Intention du joueur. `revision` la lie à l'état pour lequel elle a été préparée.

const CombatCommand := preload("res://scripts/core/combat_command.gd")

const MOVE: StringName = &"pas"
const STAFF: StringName = &"baton"
const EMBER: StringName = &"braise"
const WAVE: StringName = &"onde"
const SPELLS: Array[StringName] = [EMBER, WAVE]
const ALL: Array[StringName] = [MOVE, STAFF, EMBER, WAVE]

var skill: StringName = MOVE
var cell: Vector2i = Vector2i.ZERO
var revision: int = 0


static func make(p_skill: StringName, p_cell: Vector2i, p_revision: int) -> CombatCommand:
	var c: CombatCommand = CombatCommand.new()
	c.skill = p_skill
	c.cell = p_cell
	c.revision = p_revision
	return c


static func label(p_skill: StringName) -> String:
	match p_skill:
		MOVE:
			return "Pas"
		STAFF:
			return "Bâton"
		EMBER:
			return "Braise"
		WAVE:
			return "Onde"
	return ""
