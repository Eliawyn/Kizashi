extends RefCounted
## Progression persistante, hors de la run. Points, nœuds, succès, connaissance et mesures.

const MetaState := preload("res://scripts/core/meta_state.gd")
const CombatState := preload("res://scripts/core/combat_state.gd")
const Scenarios := preload("res://scripts/core/scenarios.gd")

const NODE_COMMON: String = "souffle"
const NODE_PERSONAL: String = "onde"
const NODES: Array[String] = [NODE_COMMON, NODE_PERSONAL]
const FAMILIES: Array[StringName] = [
	Scenarios.FAMILY_KILN, Scenarios.FAMILY_MARSH, Scenarios.FAMILY_THRESHOLD]
const MEASURES: Array[String] = ["turns", "damage", "intents", "braise", "onde"]

## Points encore disponibles.
var points: int = 0
## Nœuds débloqués, dans l'ordre d'achat.
var nodes: Array[String] = []
## Niveaux acquis et équipés du jalon D. id -> niveau.
var levels: Dictionary = {}
var equipped: Dictionary = {}
var budget: int = 8
var migrated_d: bool = false
var weapon: String = "baton"
## Comparaison : intentions complètes dès le début de la prochaine salle.
var full_intents: bool = false
## famille -> {met, wins}
var families: Dictionary = {}
## Succès déjà acquis : "four_rencontre", "four_trois", etc.
var achievements: Array[String] = []
## Mesures cumulées, jamais envoyées hors de l'appareil.
var measures: Dictionary = {}


func _init() -> void:
	for family: StringName in FAMILIES:
		families[family] = {"met": 0, "wins": 0}
	for key: String in MEASURES:
		measures[key] = 0


func has_node(id: String) -> bool:
	return id in nodes


func family_met(family: StringName) -> int:
	return int((families.get(family, {}) as Dictionary).get("met", 0))


func family_wins(family: StringName) -> int:
	return int((families.get(family, {}) as Dictionary).get("wins", 0))


func to_dict() -> Dictionary:
	var known: Dictionary = {}
	for family: StringName in FAMILIES:
		known[String(family)] = {
			"met": family_met(family),
			"wins": family_wins(family),
		}
	var totals: Dictionary = {}
	for key: String in MEASURES:
		totals[key] = int(measures.get(key, 0))
	var bought: Array[String] = []
	for id: String in nodes:
		bought.append(id)
	var earned: Array[String] = []
	for id: String in achievements:
		earned.append(id)
	return {
		"points": points, "nodes": bought, "full_intents": full_intents,
		"families": known, "achievements": earned, "measures": totals,
		"levels": levels.duplicate(), "equipped": equipped.duplicate(),
		"budget": budget, "migrated_d": migrated_d, "weapon": weapon,
	}


## Reconstruit une progression, ou renvoie null si la moindre donnée est incohérente.
static func from_dict(data: Dictionary) -> MetaState:
	if not CombatState.is_whole(data.get("points")) or int(data["points"]) < 0:
		return null
	if not data.get("nodes") is Array or not data.get("achievements") is Array:
		return null
	if not data.get("full_intents") is bool:
		return null
	if not data.get("families") is Dictionary or not data.get("measures") is Dictionary:
		return null
	var meta: MetaState = MetaState.new()
	meta.points = int(data["points"])
	meta.full_intents = bool(data["full_intents"])
	for id: Variant in data["nodes"]:
		if not id is String or str(id) in meta.nodes:
			return null
		if not str(id) in NODES and not str(id) in ["V1", "I2"]:
			return null
		meta.nodes.append(str(id))
	if data.get("levels") is Dictionary:
		for key: Variant in data["levels"]:
			if CombatState.is_whole(data["levels"][key]):
				meta.levels[str(key)] = int(data["levels"][key])
	if data.get("equipped") is Dictionary:
		for key: Variant in data["equipped"]:
			if CombatState.is_whole(data["equipped"][key]):
				meta.equipped[str(key)] = int(data["equipped"][key])
	if CombatState.is_whole(data.get("budget", 8)):
		meta.budget = maxi(1, int(data.get("budget", 8)))
	if data.get("migrated_d") is bool:
		meta.migrated_d = data["migrated_d"]
	if data.get("weapon") is String and str(data["weapon"]) in ["baton", "katana", "naginata", "maillet"]:
		meta.weapon = str(data["weapon"])
	if not meta.migrated_d:
		var Talents = load("res://scripts/core/talents.gd")
		Talents.migrate_legacy(meta)
		meta.migrated_d = true
	for family: StringName in FAMILIES:
		var entry: Variant = (data["families"] as Dictionary).get(String(family))
		if not entry is Dictionary:
			return null
		if not CombatState.is_whole((entry as Dictionary).get("met")) or not CombatState.is_whole((entry as Dictionary).get("wins")):
			return null
		var met: int = int(entry["met"])
		var wins: int = int(entry["wins"])
		if met < 0 or met > 1 or wins < 0 or (wins > 0 and met == 0):
			return null
		meta.families[family] = {"met": met, "wins": wins}
	for id: Variant in data["achievements"]:
		if not id is String or str(id) in meta.achievements or not _known_achievement(str(id)):
			return null
		meta.achievements.append(str(id))
	for key: String in MEASURES:
		var value: Variant = (data["measures"] as Dictionary).get(key)
		if not CombatState.is_whole(value) or int(value) < 0:
			return null
		meta.measures[key] = int(value)
	return meta


static func empty() -> MetaState:
	return MetaState.new()


static func achievement_id(family: StringName, kind: String) -> String:
	return "%s_%s" % [family, kind]


static func _known_achievement(id: String) -> bool:
	for family: StringName in FAMILIES:
		if id == achievement_id(family, "rencontre") or id == achievement_id(family, "trois"):
			return true
	return false
