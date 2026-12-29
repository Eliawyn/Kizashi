extends Node2D
## Plateau et acteurs. Affiche un état ou rejoue une liste d'événements déjà résolus.
## Rien ici ne peut modifier l'issue du combat.

signal sound_requested(key: StringName)
signal actors_moved

const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const Planner := preload("res://scripts/core/enemy_planner.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")
const Actor := preload("res://scripts/view/actor.gd")
const Baked := preload("res://scripts/view/baked.gd")
const Plateau := preload("res://scripts/view/painters/plateau.gd")
const TacticalLayer := preload("res://scripts/view/tactical_layer.gd")
const FxLayer := preload("res://scripts/view/fx_layer.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Synth := preload("res://scripts/audio/synth.gd")
const FLAME: Shader = preload("res://scripts/view/shaders/flamme.gdshader")

const ROCK_ID: int = 100
const FIRE_ID: int = -1
const WATER_ID: int = -2
const STEAM_ID: int = 1000
const GHOST_ALPHA: float = 0.6

var reduced_motion: bool = false
var tactics: TacticalLayer
var fx: FxLayer
var actors: Node2D

var _base: Baked
var _density: float = 1.0
var _units: Dictionary = {}
var _rocks: Dictionary = {}
var _grounds: Dictionary = {}
var _ghosts: Array[Actor] = []
var _animating: bool = false


func _init() -> void:
	_base = Baked.new(Plateau.new())
	add_child(_base)
	tactics = TacticalLayer.new()
	add_child(tactics)
	actors = Node2D.new()
	add_child(actors)
	add_child(tactics.over)
	fx = FxLayer.new()
	add_child(fx)


func _process(_delta: float) -> void:
	if _animating:
		sort_actors()
		actors_moved.emit()


## `pixel_ratio` : pixels physiques par unité logique.
func place(board: Transform2D, pixel_ratio: float) -> void:
	transform = board
	var density: float = board.x.x * pixel_ratio
	if is_equal_approx(density, _density) and _base.density > 0.0:
		return
	_density = density
	rebake()


func set_theme(theme: StringName) -> void:
	var plateau: Plateau = _base.painter as Plateau
	if plateau.theme == theme:
		return
	plateau.theme = theme
	_base.bake(_density)


func rebake() -> void:
	_base.bake(_density)
	for child: Node in actors.get_children():
		(child as Actor).baked.bake(_density)


func unit_actor(id: int) -> Actor:
	return _units.get(id)


func rock_actor(cell: Vector2i) -> Actor:
	return _rocks.get(cell)


func _spawn(id: int, kind: StringName, cell: Vector2i, variant: int = 0) -> Actor:
	var actor: Actor = Actor.new()
	actor.setup(id, kind, variant)
	actor.cell = cell
	actor.position = IsoGrid.center(cell)
	actors.add_child(actor)
	if kind == CombatState.FIRE:
		actor.baked.set_shader(FLAME)
		actor.baked.set_effect(&"amount", 0.0 if reduced_motion else 0.055)
	elif kind == CombatState.STEAM:
		actor.baked.set_shader(FLAME)
		actor.baked.set_effect(&"amount", 0.0 if reduced_motion else 0.03)
		actor.baked.set_effect(&"speed", 2.2)
	actor.baked.bake(_density)
	return actor


## Aligne exactement l'affichage sur un état. Sert au départ, après animation et à l'annulation.
func sync(s: CombatState) -> void:
	_animating = false
	clear_ghosts()
	fx.clear()
	for id: int in _units.keys():
		if s.unit(id) == null:
			_units[id].queue_free()
			_units.erase(id)
	for u: UnitState in s.units:
		var actor: Actor = _units.get(u.id)
		if actor != null and actor.kind != u.kind:
			actor.queue_free()
			actor = null
		if actor == null:
			actor = _spawn(u.id, u.kind, u.cell)
			_units[u.id] = actor
		actor.cell = u.cell
		actor.position = IsoGrid.center(u.cell)
		actor.shown_hp = u.hp
		actor.body.position = Vector2.ZERO
		actor.body.rotation = 0.0
		actor.baked.set_effect(&"dissolve", 1.0 if u.hp <= 0 else 0.0)
		actor.baked.set_effect(&"flash", 0.0)
	_orient(s)
	_sync_rocks(s)
	show_ground(s.terrain, s.terrain)
	sort_actors()


func _sync_rocks(s: CombatState) -> void:
	for cell: Vector2i in _rocks.keys():
		if not s.obstacles.has(cell):
			_rocks[cell].queue_free()
			_rocks.erase(cell)
	for cell: Vector2i in s.obstacles:
		var kind: StringName = &"rocher"
		if StringName(str(s.obstacles[cell].get("kind", ""))) == &"arbre":
			kind = &"arbre_abime" if int(s.obstacles[cell].get("hp", 12)) <= 6 else &"arbre"
		if _rocks.has(cell) and _rocks[cell].kind != kind:
			_rocks[cell].queue_free()
			_rocks.erase(cell)
		if not _rocks.has(cell):
			var index: int = IsoGrid.reading_index(cell)
			_rocks[cell] = _spawn(ROCK_ID + index, kind, cell, index % 5)


## Les ennemis regardent la cible connue de tous, jamais leur intention cachée.
func _orient(s: CombatState) -> void:
	var target: UnitState = Planner.priority_target(s)
	for u: UnitState in s.units:
		if u.team == UnitState.TEAM_ENEMY and _units.has(u.id):
			_units[u.id].face(IsoGrid.center(target.cell))


## Affiche `ground` ; les cases qui diffèrent de `real` sont translucides, donc encore à confirmer.
func show_ground(ground: Dictionary, real: Dictionary) -> void:
	for cell: Vector2i in _grounds.keys():
		if ground.get(cell, &"") != _grounds[cell].kind:
			_grounds[cell].queue_free()
			_grounds.erase(cell)
	for cell: Vector2i in ground:
		if not _grounds.has(cell):
			_set_ground(cell, ground[cell])
		_grounds[cell].set_opacity(1.0 if real.get(cell, &"") == ground[cell] else 0.6)
	sort_actors()


func _set_ground(cell: Vector2i, kind: StringName) -> void:
	if _grounds.has(cell):
		_grounds[cell].queue_free()
		_grounds.erase(cell)
	if kind == &"":
		return
	var id: int = FIRE_ID
	if kind == CombatState.STEAM:
		id = STEAM_ID
	elif kind == CombatState.WATER:
		id = WATER_ID
	_grounds[cell] = _spawn(id, kind, cell)


func sort_actors() -> void:
	var list: Array[Node] = actors.get_children()
	list.sort_custom(func(a: Actor, b: Actor) -> bool:
		return IsoGrid.drawn_before(a.position, a.id, b.position, b.id))
	for i: int in range(list.size()):
		if actors.get_child(i) != list[i]:
			actors.move_child(list[i], i)


# --- Aperçu --------------------------------------------------------------------------------------

func clear_ghosts() -> void:
	for ghost: Actor in _ghosts:
		ghost.queue_free()
	_ghosts.clear()


func add_ghost(unit_id: int, cell: Vector2i) -> void:
	var source: Actor = _units.get(unit_id)
	if source == null or source.cell == cell:
		return
	var ghost: Actor = _spawn(unit_id, source.kind, cell)
	ghost.body.scale = source.body.scale
	ghost.set_opacity(GHOST_ALPHA)
	ghost.baked.set_effect(&"ghost", 0.75)
	_ghosts.append(ghost)
	sort_actors()


func ghost_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for ghost: Actor in _ghosts:
		cells.append(ghost.cell)
	return cells


## Rend translucides les rochers et unités dessinés devant une case importante.
func reveal(cells: Array[Vector2i]) -> void:
	for source: Dictionary in [_rocks, _units]:
		for key: Variant in source:
			var actor: Actor = source[key]
			var hides: bool = false
			for cell: Vector2i in cells:
				if (actor.cell - cell) in [Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 1)]:
					hides = true
			if actor.cell in cells:
				hides = false
			actor.set_opacity(0.5 if hides else 1.0)


## Unité dont la silhouette est sous le doigt, la plus proche du joueur d'abord. -1 si aucune.
func unit_under(local: Vector2) -> int:
	var list: Array[Node] = actors.get_children()
	list.reverse()
	for child: Node in list:
		var actor: Actor = child
		if _units.get(actor.id) == actor and actor.covers(local):
			return actor.id
	return -1


# --- Lecture des événements ----------------------------------------------------------------------

func play(events: Array[Dictionary]) -> void:
	clear_ghosts()
	_animating = true
	for event: Dictionary in events:
		await _play_event(event)
	_animating = false


func _wait(seconds: float) -> void:
	if not reduced_motion:
		await get_tree().create_timer(seconds).timeout


func _play_event(event: Dictionary) -> void:
	match event["type"]:
		&"move":
			await _play_move(event)
		&"cast":
			var bolt: Color = Color("e8642a") if event["spell"] == &"braise" else Color("2f8f89")
			_units[event["unit"]].face(IsoGrid.center(event["to"]))
			await _play_bolt(event["from"], event["to"], bolt)
			sound_requested.emit(Synth.FIRE if event["spell"] == &"braise" else Synth.WATER)
			_splash(IsoGrid.center(event["to"]) + Vector2(0, -16), bolt)
		&"shot":
			_units[event["unit"]].face(IsoGrid.center(event["to"]))
			await _play_bolt(event["from"], event["to"], Color("d8481f"))
		&"strike":
			await _play_strike(event)
		&"push":
			await _play_push(event)
		&"mark", &"zone", &"shield", &"seal":
			await _wait(0.18)
		&"spawn":
			_spawn_unit(event)
			await _wait(0.28)
		&"ground":
			_set_ground(event["cell"], event["kind"])
			sort_actors()
			await _wait(0.16)
		&"damage":
			await _play_damage(event)
		&"heal":
			_units[event["unit"]].shown_hp = event["hp"]
			sound_requested.emit(Synth.HEAL)
			_number(event["unit"], "+%d" % event["amount"], Palette.HEAL)
			await _wait(0.4)
		&"death":
			await _play_death(event["unit"])
		&"wait":
			await _wait(0.2)
		&"end":
			sound_requested.emit(Synth.VICTORY if event["phase"] == CombatState.VICTORY else Synth.DEFEAT)


func _play_move(event: Dictionary) -> void:
	var actor: Actor = _units[event["unit"]]
	for cell: Vector2i in event["path"]:
		var goal: Vector2 = IsoGrid.center(cell)
		actor.face(goal)
		actor.cell = cell
		if reduced_motion:
			actor.position = goal
			continue
		var time: float = 0.1 if event["charge"] else 0.2
		var glide: Tween = create_tween()
		glide.tween_property(actor, "position", goal, time)
		if not event["charge"]:
			glide.parallel().tween_method(func(t: float) -> void: actor.body.position.y = -13.0 * sin(PI * t), 0.0, 1.0, time)
		await glide.finished
		sound_requested.emit(Synth.STEP)
	if reduced_motion:
		sound_requested.emit(Synth.STEP)


func _play_bolt(from: Vector2i, to: Vector2i, color: Color) -> void:
	if reduced_motion:
		return
	var lift: Vector2 = Vector2(0, -30)
	var time: float = 0.12 + 0.03 * IsoGrid.manhattan(from, to)
	fx.add(&"bolt", IsoGrid.center(from) + lift, time, {"to": IsoGrid.center(to) + lift, "color": color})
	await _wait(time)


func _play_push(event: Dictionary) -> void:
	var actor: Actor = _units.get(event["unit"])
	if actor == null:
		return
	var goal: Vector2 = IsoGrid.center(event["cell"])
	actor.cell = event["cell"]
	if reduced_motion:
		actor.position = goal
		return
	var glide: Tween = create_tween()
	glide.tween_property(actor, "position", goal, 0.18)
	await glide.finished


func _spawn_unit(event: Dictionary) -> void:
	if _units.has(event["unit"]):
		return
	var actor: Actor = _spawn(event["unit"], event["kind"], event["cell"])
	actor.shown_hp = event["hp"]
	_units[event["unit"]] = actor
	sort_actors()
	sound_requested.emit(Synth.STEP)


func _play_strike(event: Dictionary) -> void:
	var actor: Actor = _units[event["unit"]]
	var goal: Vector2 = IsoGrid.center(event["to"])
	actor.face(goal)
	if reduced_motion:
		return
	var lunge: Tween = create_tween()
	lunge.tween_property(actor.body, "position", (goal - actor.position) * 0.32, 0.09)
	lunge.tween_property(actor.body, "position", Vector2.ZERO, 0.14)
	await _wait(0.09)


func _play_damage(event: Dictionary) -> void:
	var actor: Actor = _units[event["unit"]]
	actor.shown_hp = event["hp"]
	sound_requested.emit(Synth.IMPACT)
	_number(event["unit"], "−%d" % event["amount"], Palette.RED)
	if reduced_motion:
		return
	_splash(actor.position + Vector2(0, -34), Palette.INK)
	var hit: Tween = create_tween()
	hit.tween_method(func(v: float) -> void: actor.baked.set_effect(&"flash", v), 0.75, 0.0, 0.26)
	var recoil: Tween = create_tween()
	recoil.tween_property(actor.body, "position:x", -9.0 * actor.body.scale.x, 0.06)
	recoil.tween_property(actor.body, "position:x", 0.0, 0.16)
	await _wait(0.42)


func _play_death(id: int) -> void:
	var actor: Actor = _units[id]
	actor.leaving = true
	if reduced_motion:
		actor.baked.set_effect(&"dissolve", 1.0)
		return
	_splash(actor.position + Vector2(0, -30), Palette.INK)
	var fade: Tween = create_tween()
	fade.tween_method(func(v: float) -> void: actor.baked.set_effect(&"dissolve", v), 0.0, 1.0, 0.6)
	await fade.finished


func _number(id: int, text: String, color: Color) -> void:
	var actor: Actor = _units[id]
	fx.add(&"number", actor.position + Vector2(0, -actor.head_height() * 0.6), 0.9, {"text": text, "color": color})


func _splash(at: Vector2, color: Color) -> void:
	if not reduced_motion:
		fx.add(&"splash", at, 0.45, {"color": color, "seed": int(at.x * 7.0 + at.y)})
