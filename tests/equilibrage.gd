extends SceneTree
## Mesure si chaque salle est gagnable, et si un jeu négligent suffit.
## godot --headless --path . --script res://tests/equilibrage.gd

const CombatState := preload("res://scripts/core/combat_state.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")
const Rules := preload("res://scripts/core/combat_rules.gd")
const Planner := preload("res://scripts/core/enemy_planner.gd")
const Dungeons := preload("res://scripts/core/dungeons.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const RunRules := preload("res://scripts/core/run_rules.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const EnemyAction := preload("res://scripts/core/enemy_action.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("salle | prudent | négligent | tours prudents")
	for first: StringName in Dungeons.CHOICES:
		var order: Array[StringName] = [first, Dungeons.MARSH if first == Dungeons.KILN else Dungeons.KILN]
		for step: Vector2i in Dungeons.steps(order):
			var place: StringName = Dungeons.THRESHOLD if step.x == 2 else order[step.x]
			var careful: Dictionary = _play(place, step.y, order, true)
			var careless: Dictionary = _play(place, step.y, order, false)
			print("%s %d (%s) | %s | %s | %d | reste %s | PV %d" % [
				place, step.y + 1, first, _word(careful), _word(careless), careful["turns"],
				careful["left"], careful["hp"]])
	print("Gardien, PV d'entrée bas")
	for first: StringName in Dungeons.CHOICES:
		var order: Array[StringName] = [first, Dungeons.MARSH if first == Dungeons.KILN else Dungeons.KILN]
		var low: Dictionary = _play(Dungeons.THRESHOLD, 0, order, true, 18)
		print("%s | %s | tours %d | PV %d" % [first, _word(low), low["turns"], low["hp"]])
	quit()


func _word(result: Dictionary) -> String:
	if result["won"]:
		return "gagnée"
	if result["turns"] >= 24:
		return "trop longue"
	return "perdue"


func _play(place: StringName, room: int, order: Array[StringName], careful: bool, hp: int = 54) -> Dictionary:
	var s: CombatState = Dungeons.build(place, room, order, 1, 2)
	s.hero().hp = mini(hp, s.hero().hp_max)
	var turns: int = 0
	while not s.is_over() and turns < 24:
		turns += 1
		if careful:
			_careful_turn(s)
		if not s.is_over():
			var actions: Array[EnemyAction] = []
			var events: Array[Dictionary] = []
			Planner.play_enemy_phase(s, actions, events)
	var left: PackedStringArray = PackedStringArray()
	for u: UnitState in s.enemies():
		left.append("%s%d" % [u.kind, u.hp])
	return {"won": s.phase == CombatState.VICTORY, "turns": s.turn, "hp": s.hero().hp, "left": ",".join(left)}


func _careful_turn(s: CombatState) -> void:
	var guard: int = 0
	while s.ap > 0 and not s.is_over() and guard < 6:
		guard += 1
		var cmd: CombatCommand = _best_action(s)
		if cmd == null:
			return
		Rules.execute(s, cmd)


## Attaque si un coup laisse l'héroïne en vie, sinon se replace.
func _best_action(s: CombatState) -> CombatCommand:
	var attack: CombatCommand = _best_among(s, [CombatCommand.STAFF, CombatCommand.EMBER, CombatCommand.WAVE], true)
	if attack != null:
		return attack
	return _best_among(s, [CombatCommand.MOVE], false)


func _best_among(s: CombatState, skills: Array[StringName], must_hurt: bool) -> CombatCommand:
	var best: CombatCommand = null
	var best_score: float = -INF
	var before: int = _enemy_hp(s)
	for skill: StringName in skills:
		if Rules.skill_block_reason(s, skill) != "":
			continue
		for cell: Vector2i in Rules.valid_cells(s, skill):
			var copy: CombatState = s.clone()
			Rules.execute(copy, CombatCommand.make(skill, cell, s.revision))
			var hurt_now: bool = _enemy_hp(copy) < before or copy.enemies().size() < s.enemies().size() \
				or copy.phase == CombatState.VICTORY
			if must_hurt and not hurt_now:
				continue
			var score: float = _score(copy)
			if not must_hurt:
				score = maxf(score, _follow_up(copy))
			if score > best_score:
				best_score = score
				best = CombatCommand.make(skill, cell, s.revision)
	if best != null and Planner.forecast(s.clone()).state.hero().hp <= 0 and best_score < -1000.0:
		return best
	return best


## Après un pas, le meilleur coup encore possible ce tour-ci.
func _follow_up(s: CombatState) -> float:
	var best: float = -INF
	var before: int = _enemy_hp(s)
	for skill: StringName in [CombatCommand.STAFF, CombatCommand.EMBER, CombatCommand.WAVE]:
		if Rules.skill_block_reason(s, skill) != "":
			continue
		for cell: Vector2i in Rules.valid_cells(s, skill):
			var copy: CombatState = s.clone()
			Rules.execute(copy, CombatCommand.make(skill, cell, s.revision))
			if _enemy_hp(copy) < before or copy.enemies().size() < s.enemies().size() or copy.phase == CombatState.VICTORY:
				best = maxf(best, _score(copy))
	return best


func _enemy_hp(s: CombatState) -> int:
	var total: int = 0
	for u: UnitState in s.enemies():
		if not s.is_sealed(u):
			total += u.hp
	return total


func _score(s: CombatState) -> float:
	if s.phase == CombatState.VICTORY:
		return 10000.0
	if s.phase == CombatState.DEFEAT:
		return -10000.0
	var after: CombatState = Planner.forecast(s).state
	if after.phase == CombatState.DEFEAT:
		return -5000.0 + after.hero().hp
	var enemy_hp: int = 0
	for u: UnitState in after.enemies():
		if not after.is_sealed(u):
			enemy_hp += u.hp
	var danger: int = 0
	var nearest: int = 20
	for u: UnitState in after.units:
		if u.mark != IsoGrid.INVALID and after.hero().cell in Rules.posed_zone(u):
			danger += 1
	for u: UnitState in after.enemies():
		if after.is_sealed(u):
			continue
		nearest = mini(nearest, absi(u.cell.x - after.hero().cell.x) + absi(u.cell.y - after.hero().cell.y))
	return after.hero().hp * 8.0 - enemy_hp * 3.0 - danger * 6.0 - nearest * 0.4 + after.ap * 0.1


func _pick(s: CombatState) -> CombatCommand:
	var forecast: Forecast = Planner.forecast(s)
	var threatened: bool = forecast.state.hero().hp < s.hero().hp
	if threatened:
		var dodge: CombatCommand = _dodge(s)
		if dodge != null:
			return dodge
	for skill: StringName in [CombatCommand.STAFF, CombatCommand.EMBER, CombatCommand.WAVE]:
		var best: CombatCommand = null
		var best_hp: int = 999
		for cell: Vector2i in Rules.valid_cells(s, skill):
			var target: UnitState = s.unit_at(cell)
			if target == null or s.is_sealed(target):
				continue
			if target.hp < best_hp:
				best_hp = target.hp
				best = CombatCommand.make(skill, cell, s.revision)
		if best != null and Rules.skill_block_reason(s, skill) == "":
			return best
	var step: CombatCommand = _approach(s)
	return step


func _dodge(s: CombatState) -> CombatCommand:
	if Rules.skill_block_reason(s, CombatCommand.MOVE) != "":
		return null
	var danger: Dictionary = {}
	for u: UnitState in s.units:
		for cell: Vector2i in Rules.posed_zone(u):
			danger[cell] = true
	if not danger.has(s.hero().cell):
		return null
	for cell: Vector2i in Rules.valid_cells(s, CombatCommand.MOVE):
		if not danger.has(cell):
			return CombatCommand.make(CombatCommand.MOVE, cell, s.revision)
	return null


func _approach(s: CombatState) -> CombatCommand:
	var goal: UnitState = null
	for u: UnitState in s.enemies():
		if s.is_sealed(u):
			continue
		if goal == null or u.hp < goal.hp:
			goal = u
	if goal == null:
		return null
	var best: CombatCommand = null
	var best_dist: int = 99
	for cell: Vector2i in Rules.valid_cells(s, CombatCommand.MOVE):
		var dist: int = absi(cell.x - goal.cell.x) + absi(cell.y - goal.cell.y)
		if dist < best_dist:
			best_dist = dist
			best = CombatCommand.make(CombatCommand.MOVE, cell, s.revision)
	return best


const Forecast := preload("res://scripts/core/forecast.gd")
