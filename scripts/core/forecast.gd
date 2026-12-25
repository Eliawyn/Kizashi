extends RefCounted
## Résultat d'une simulation : actions prévues, événements et état d'arrivée.

const CombatState := preload("res://scripts/core/combat_state.gd")
const EnemyAction := preload("res://scripts/core/enemy_action.gd")

var actions: Array[EnemyAction] = []
var events: Array[Dictionary] = []
var state: CombatState


func action_of(unit_id: int) -> EnemyAction:
	for a: EnemyAction in actions:
		if a.unit_id == unit_id:
			return a
	return null
