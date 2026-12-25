extends RefCounted
## Aperçu d'une commande : l'état réel n'a pas bougé, tout est calculé sur des copies.

const CombatState := preload("res://scripts/core/combat_state.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")
const Forecast := preload("res://scripts/core/forecast.gd")

var command: CombatCommand
var ok: bool = false
var reason: String = ""
var cost: int = 0
var path: Array[Vector2i] = []
var events: Array[Dictionary] = []
var state_after: CombatState
var before: Forecast
var after: Forecast
