extends RefCounted
## Résolveur commun des déplacements forcés. `preview` ne modifie jamais l'état.

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")


static func anchored(u: UnitState) -> bool:
	return u != null and u.kind == CombatState.GUARDIAN


## {path, dest, remaining, collision, hit_id, collateral, blocked}
static func preview(s: CombatState, target: UnitState, dir: Vector2i, steps: int, coeff: int,
		stop_at: Vector2i = IsoGrid.INVALID) -> Dictionary:
	var path: Array[Vector2i] = []
	if target == null:
		return _result(path, IsoGrid.INVALID, steps, 0, -1, 0, &"absent")
	var cell: Vector2i = target.cell
	var remaining: int = maxi(0, steps)
	var hit_id: int = -1
	var blocked: StringName = &""
	if target.hp <= 0 or anchored(target) or dir == Vector2i.ZERO:
		return _result(path, target.cell, remaining, 0, -1, 0, &"ancre")
	while remaining > 0:
		if stop_at != IsoGrid.INVALID and cell == stop_at:
			break
		var next: Vector2i = cell + dir
		if not IsoGrid.in_grid(next):
			blocked = &"bord"
			break
		if s.obstacles.has(next) and bool(s.obstacles[next]["blocks_move"]):
			blocked = &"rocher"
			break
		var other: UnitState = s.unit_at(next)
		if other != null:
			hit_id = other.id
			blocked = &"unite"
			break
		path.append(next)
		cell = next
		remaining -= 1
		if stop_at != IsoGrid.INVALID and cell == stop_at:
			break
	var collision: int = remaining * coeff if blocked != &"" else 0
	var collateral: int = remaining * regles.collateral_per_cell if blocked == &"unite" else 0
	return _result(path, cell, remaining, collision, hit_id, collateral, blocked)


static func _result(path: Array[Vector2i], dest: Vector2i, remaining: int, collision: int,
		hit_id: int, collateral: int, blocked: StringName) -> Dictionary:
	return {
		"path": path, "dest": dest, "remaining": remaining, "collision": collision,
		"hit_id": hit_id, "collateral": collateral, "blocked": blocked,
	}
