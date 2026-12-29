extends RefCounted
## Sauvegarde locale versionnée : écriture temporaire, relecture, copie de secours, remplacement.

## Une version contient la run, le combat d'entraînement, le guide et la progression.

const CombatState := preload("res://scripts/core/combat_state.gd")
const RunState := preload("res://scripts/core/run_state.gd")
const MetaState := preload("res://scripts/core/meta_state.gd")

const VERSION: int = 5
const FILE_NAME: String = "kizashi_combat.json"

const NONE: StringName = &"aucune"
const MAIN: StringName = &"principale"
const BACKUP: StringName = &"secours"
const BROKEN: StringName = &"irrecuperable"

var folder: String


func _init(p_folder: String = "user://") -> void:
	folder = p_folder
	if not DirAccess.dir_exists_absolute(folder):
		DirAccess.make_dir_recursive_absolute(folder)


func main_path() -> String:
	return folder.path_join(FILE_NAME)


func temp_path() -> String:
	return main_path() + ".tmp"


func backup_path() -> String:
	return main_path() + ".bak"


## `training` et `run` peuvent être nuls. `meta` nul écrit une progression vierge.
func write(training: CombatState, guide: Dictionary, run: RunState = null, meta: MetaState = null) -> bool:
	var progression: MetaState = meta if meta != null else MetaState.empty()
	var body: Dictionary = {
		"version": VERSION, "scaled_e": true,
		"combat": training.to_dict() if training != null else null,
		"run": run.to_dict() if run != null else null,
		"progression": {"guide": guide, "meta": progression.to_dict()},
	}
	var file: FileAccess = FileAccess.open(temp_path(), FileAccess.WRITE)
	if file == null:
		push_warning("Sauvegarde impossible : %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(body, "  "))
	file.close()
	if _read(temp_path()).is_empty():
		push_warning("Sauvegarde temporaire illisible, l'ancienne est conservée.")
		return false
	# Un fichier principal abîmé ne doit jamais écraser une copie de secours saine.
	if not _read(main_path()).is_empty():
		if FileAccess.file_exists(backup_path()):
			DirAccess.remove_absolute(backup_path())
		DirAccess.rename_absolute(main_path(), backup_path())
	elif FileAccess.file_exists(main_path()):
		DirAccess.remove_absolute(main_path())
	return DirAccess.rename_absolute(temp_path(), main_path()) == OK


## {status, state, run, guide, meta}. `state` est le combat d'entraînement ; lui et `run` peuvent être nuls.
func read() -> Dictionary:
	var found: bool = false
	# Le fichier temporaire n'existe que si l'application a été coupée juste avant le remplacement.
	for path: String in [main_path(), temp_path(), backup_path()]:
		if not FileAccess.file_exists(path):
			continue
		found = true
		var content: Dictionary = _read(path)
		if not content.is_empty():
			content["status"] = MAIN if path == main_path() else BACKUP
			return content
	return {"status": BROKEN if found else NONE, "state": null, "run": null, "guide": {}, "meta": MetaState.empty()}


func clear() -> void:
	for path: String in [main_path(), temp_path(), backup_path()]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parser: JSON = JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary:
		return {}
	var body: Dictionary = parser.data
	var version: Variant = body.get("version")
	if not CombatState.is_whole(version):
		return {}
	if int(version) == 1:
		_migrate_v1(body)
	elif int(version) == 2:
		_migrate_v2(body)
	elif int(version) == 3:
		_migrate_v3(body)
	elif int(version) == 4:
		_migrate_v4(body)
	elif int(version) != VERSION:
		return {}
	if not body.has("combat") or not body.has("run"):
		return {}
	var state: CombatState = null
	if body["combat"] != null:
		state = CombatState.from_dict(body["combat"]) if body["combat"] is Dictionary else null
		if state == null:
			return {}
	var run: RunState = null
	if body["run"] != null:
		run = RunState.from_dict(body["run"]) if body["run"] is Dictionary else null
		if run == null:
			return {}
	var guide: Dictionary = {}
	var meta: MetaState = MetaState.empty()
	var progression: Variant = body.get("progression")
	if progression is Dictionary and (progression as Dictionary).get("guide") is Dictionary:
		guide = progression["guide"]
	if progression is Dictionary and (progression as Dictionary).get("meta") is Dictionary:
		var parsed: MetaState = MetaState.from_dict(progression["meta"])
		# Une progression abîmée est écartée seule : la run et l'entraînement restent lisibles.
		if parsed != null:
			meta = parsed
	return {"state": state, "run": run, "guide": guide, "meta": meta}


## Le jalon A ne connaissait qu'un combat : il devient le combat d'entraînement, sans run.
## Une donnée manquante laisse le corps invalide, donc écarté plus loin par la validation.
func _migrate_v1(body: Dictionary) -> void:
	body["run"] = null
	if not body.get("combat") is Dictionary:
		body["combat"] = false
		_migrate_v2(body)
		return
	var combat: Dictionary = body["combat"]
	combat.merge({"bonus": {}, "waves": [], "waves_total": 0})
	if combat.get("units") is Array:
		for entry: Variant in combat["units"]:
			if entry is Dictionary:
				(entry as Dictionary).merge({"shield": 0, "shield_from": -1, "mark": [-1, -1]})
	if combat.get("knowledge") is Dictionary and (combat["knowledge"] as Dictionary).has("four"):
		for family: String in ["marais", "seuil"]:
			(combat["knowledge"] as Dictionary).merge({family: combat["knowledge"]["four"]})
	_migrate_v2(body)


## Le jalon B n'avait pas de progression. Une run déjà commencée garde ses intentions complètes.
## Un bilan déjà atteint ne reçoit pas de points rétroactifs.
func _migrate_v2(body: Dictionary) -> void:
	var guide: Dictionary = {}
	var progression: Variant = body.get("progression")
	if progression is Dictionary and (progression as Dictionary).get("guide") is Dictionary:
		guide = progression["guide"]
	body["progression"] = {"guide": guide, "meta": MetaState.empty().to_dict()}
	if body.get("run") is Dictionary:
		var run: Dictionary = body["run"]
		run.merge({
			"tree_hp": 0, "tree_wave": 0, "credited": str(run.get("phase", "")) == "bilan",
			"points_gained": 0, "legacy_full": true,
			"measures": {"turns": 0, "damage": 0, "intents": 0, "braise": 0, "onde": 0},
			"fight_families": [],
		})
	body["version"] = 3
	_migrate_v3(body)


## Copie de secours déjà écrite par `write`. Souffle et Onde longue deviennent V1 et I2.
func _migrate_v3(body: Dictionary) -> void:
	var progression: Variant = body.get("progression")
	if progression is Dictionary and (progression as Dictionary).get("meta") is Dictionary:
		var meta: Dictionary = progression["meta"]
		var levels: Dictionary = meta.get("levels", {})
		var equipped: Dictionary = meta.get("equipped", {})
		var nodes: Array = meta.get("nodes", [])
		if "souffle" in nodes and not levels.has("V1"):
			levels["V1"] = 1
			equipped["V1"] = 1
		if "onde" in nodes and not levels.has("I2"):
			levels["I2"] = 1
			equipped["I2"] = 1
		meta["levels"] = levels
		meta["equipped"] = equipped
		meta["budget"] = int(meta.get("budget", 8))
		meta["migrated_d"] = true
	body["version"] = 4
	_migrate_v4(body)


## Échelle E : PV, boucliers et bonus de PV ×3, une seule fois.
func _migrate_v4(body: Dictionary) -> void:
	if body.get("scaled_e") == true:
		body["version"] = VERSION
		return
	_scale_combat(body.get("combat"))
	if body.get("run") is Dictionary:
		var run: Dictionary = body["run"]
		if CombatState.is_whole(run.get("hp")):
			run["hp"] = int(run["hp"]) * 3
		if CombatState.is_whole(run.get("tree_hp")):
			run["tree_hp"] = int(run["tree_hp"]) * 3
		_scale_combat(run.get("combat"))
		if run.get("results") is Array:
			for entry: Variant in run["results"]:
				if entry is Dictionary and CombatState.is_whole((entry as Dictionary).get("hp")):
					(entry as Dictionary)["hp"] = int(entry["hp"]) * 3
	body["scaled_e"] = true
	body["version"] = VERSION


func _scale_combat(raw: Variant) -> void:
	if not raw is Dictionary:
		return
	var combat: Dictionary = raw
	if combat.get("units") is Array:
		for entry: Variant in combat["units"]:
			if not entry is Dictionary:
				continue
			var unit: Dictionary = entry
			if CombatState.is_whole(unit.get("hp")):
				unit["hp"] = int(unit["hp"]) * 3
			if CombatState.is_whole(unit.get("hp_max")):
				unit["hp_max"] = int(unit["hp_max"]) * 3
			if CombatState.is_whole(unit.get("shield")):
				unit["shield"] = int(unit["shield"]) * 3
