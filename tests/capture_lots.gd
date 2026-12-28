extends SceneTree
## Captures de vérification des écrans illustrés. Ne fait pas partie de la suite.

const SCENE: PackedScene = preload("res://scenes/combat.tscn")
const Scene := preload("res://scripts/ui/combat_scene.gd")
const Dungeons := preload("res://scripts/core/dungeons.gd")
const CombatState := preload("res://scripts/core/combat_state.gd")
const UnitState := preload("res://scripts/core/unit_state.gd")
const RunState := preload("res://scripts/core/run_state.gd")

const SIZES: Array[Vector2i] = [Vector2i(360, 640), Vector2i(390, 844), Vector2i(430, 932)]

var _out: String = ""
var scene: Scene


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_out = "/tmp/kizashi-lots-0-4"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	for size: Vector2i in SIZES:
		await _capture_size(size)
	quit()


func _capture_size(size: Vector2i) -> void:
	root.size = size
	DisplayServer.window_set_size(size)
	var folder: String = "user://capture-lots-%dx%d" % [size.x, size.y]
	scene = SCENE.instantiate()
	scene.data_folder = folder
	scene.forced_insets = Vector4.ZERO
	root.add_child(scene)
	await _frames(4)
	scene._show_home()
	await _frames(3)
	await _shot("accueil", size)
	scene._show_trees()
	await _frames(3)
	await _shot("arbres", size)
	scene._begin_run()
	await _frames(3)
	await _shot("hub", size)
	scene._on_dungeon(Dungeons.KILN)
	scene._on_enter_stage()
	await _frames(4)
	await _shot("combat", size)
	_win_fight()
	scene._show_result()
	await _frames(3)
	await _shot("victoire", size)
	if scene.notice.primary != null:
		scene.notice.primary.pressed.emit()
	else:
		scene._after_run_fight()
	await _wait_until(func() -> bool: return scene.bonus_page.visible, 24)
	print("bonus phase=", scene.session.run.phase, " visible=", scene.bonus_page.visible)
	await _shot("bonus", size)
	scene.session.run.phase = RunState.REPORT
	if scene.session.run.results.is_empty():
		scene.session.run.results.append({"stage": 0, "room": 0, "turns": 1, "hp": scene.session.run.hp, "won": true})
	scene.session.run.order = [Dungeons.KILN, Dungeons.MARSH]
	scene._show_report()
	await _frames(3)
	await _shot("bilan", size)
	scene.session.run.phase = RunState.HUB
	scene.session.run.stage = 2
	scene.session.run.order = [Dungeons.KILN, Dungeons.MARSH]
	scene._show_hub()
	await _frames(3)
	await _shot("seuil", size)
	scene.queue_free()
	await _frames(2)


func _win_fight() -> void:
	var kept: Array[UnitState] = [scene.session.run.combat.hero()]
	scene.session.run.combat.units = kept
	scene.session.run.combat.waves.clear()
	scene.session.run.combat.phase = CombatState.VICTORY
	scene.session.state = scene.session.run.combat
	scene.session.in_run = true
	scene.session._commit()
	scene.board.sync(scene.session.state)


func _shot(name: String, size: Vector2i) -> void:
	await _frames(2)
	var image: Image = root.get_texture().get_image()
	var path: String = _out.path_join("lots-0-4-%s-%dx%d.png" % [name, size.x, size.y])
	image.save_png(path)
	print("saved ", path, " ", image.get_width(), "x", image.get_height())


func _frames(count: int) -> void:
	for i: int in range(count):
		await process_frame


func _wait_until(predicate: Callable, limit: int) -> void:
	for i: int in range(limit):
		if predicate.call():
			return
		await process_frame
