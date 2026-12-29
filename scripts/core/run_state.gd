extends RefCounted
## État complet et sérialisable d'une run. Aucune règle ici, seulement des données et leur validation.

const RunState := preload("res://scripts/core/run_state.gd")
const CombatState := preload("res://scripts/core/combat_state.gd")
const MetaFamilies := preload("res://scripts/core/meta_state.gd")
const Dungeons := preload("res://scripts/core/dungeons.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")

const HUB: StringName = &"hub"
const COMBAT: StringName = &"combat"
const ROOM_BONUS: StringName = &"bonus_salle"
const EXIT_BONUS: StringName = &"bonus_sortie"
const REPORT: StringName = &"bilan"
const PHASES: Array[StringName] = [HUB, COMBAT, ROOM_BONUS, EXIT_BONUS, REPORT]

const ROOM_CHOICES: Array[String] = ["ember_damage", "wave_range", "gust_range", "hook_damage",
	"menhir_damage", "rubble_damage", "blaze_damage", "frost_damage", "rain_range", "spores_turns"]
const EXIT_CHOICES: Array[String] = ["hero_hp", "staff_damage", "staff_focus", "room_shield"]
const SPELL_CHOICES: Array[StringName] = [&"braise", &"onde", &"rafale", &"grappin",
	&"menhir", &"eboulis", &"brasier", &"spores", &"givre", &"averse"]

var phase: StringName = HUB
## Les deux donjons dans l'ordre choisi. Vide tant que l'ordre n'est pas arrêté.
var order: Array[StringName] = []
## Étape en cours : 0 et 1 pour les donjons, 2 pour le Seuil.
var stage: int = 0
var room: int = 0
var hp: int = 0
## Bonus reçus, dans l'ordre : {key, stage, exit}. La paire (stage, exit) est unique.
var bonuses: Array[Dictionary] = []
## Un résultat par combat fini : {stage, room, turns, hp, won}.
var results: Array[Dictionary] = []
var seed: int = 0
var knowledge_level: int = 2
## Combat de la salle en cours, nul hors de la phase combat.
var combat: CombatState = null
## Bonus d'arbre figés au début de la run.
var tree_hp: int = 0
var tree_wave: int = 0
## Vrai une fois les points du bilan crédités.
var credited: bool = false
var points_gained: int = 0
## Run migrée du jalon B : la connaissance reste au niveau 2 jusqu'à la fin.
var legacy_full: bool = false
## Mesures de cette run : tours, dégâts, intentions, sorts.
var measures: Dictionary = {"turns": 0, "damage": 0, "intents": 0, "braise": 0, "onde": 0}
## Familles apparues dans le combat en cours. Les morts quittent l'état, pas cette liste.
var fight_families: Array[StringName] = []
## Paire équipée pour l'étape en cours. Conservée d'une salle à l'autre.
var spells: Array[StringName] = [&"braise", &"onde"]
## Bonus d'arbre figés au début de la run.
var talent_bonus: Dictionary = {}
var v3_used: bool = false
var v5_used: bool = false
var weapon: StringName = &"baton"


func hp_max() -> int:
	return regles.hero_hp + tree_hp + regles.bonus_hero_hp * _count("hero_hp", -1)


## Bonus de combat actifs à l'étape en cours. Ceux d'une salle ne valent que pour leur donjon.
func active_bonus() -> Dictionary:
	var active: Dictionary = {}
	for key: String in CombatState.BONUSES:
		var room_bonus: bool = key in ROOM_CHOICES
		var count: int = _count(key, stage if room_bonus else -1)
		if count > 0:
			active[key] = count * regles.bonus_value(key)
	for key: String in talent_bonus:
		active[key] = int(active.get(key, 0)) + int(talent_bonus[key])
	if tree_wave > 0 and &"onde" in spells and not talent_bonus.has("wave_range"):
		active["wave_range"] = int(active.get("wave_range", 0)) + tree_wave
	if _count("staff_damage", -1) > 0 and not active.has("staff_focus"):
		active["staff_focus"] = regles.bonus_staff_damage
	return active


func has_bonus(p_stage: int, at_exit: bool) -> bool:
	return bonuses.any(func(b: Dictionary) -> bool: return b["stage"] == p_stage and b["exit"] == at_exit)


func place() -> StringName:
	return place_of(stage)


func place_of(p_stage: int) -> StringName:
	if p_stage >= order.size():
		return Dungeons.THRESHOLD if p_stage == 2 else &""
	return order[p_stage]


func is_won() -> bool:
	return phase == REPORT and not results.is_empty() and bool(results[-1]["won"])


func total_turns() -> int:
	var total: int = 0
	for r: Dictionary in results:
		total += int(r["turns"])
	return total


## Nombre de bonus de ce type, tous donjons confondus si `p_stage` est négatif.
func _count(key: String, p_stage: int) -> int:
	var total: int = 0
	for b: Dictionary in bonuses:
		if b["key"] == key and (p_stage < 0 or b["stage"] == p_stage):
			total += 1
	return total


func to_dict() -> Dictionary:
	var names: Array[String] = []
	for id: StringName in order:
		names.append(String(id))
	return {
		"phase": String(phase), "order": names, "stage": stage, "room": room, "hp": hp,
		"bonuses": bonuses.duplicate(true), "results": results.duplicate(true), "seed": str(seed),
		"knowledge_level": knowledge_level, "combat": combat.to_dict() if combat != null else null,
		"tree_hp": tree_hp, "tree_wave": tree_wave, "credited": credited,
		"points_gained": points_gained, "legacy_full": legacy_full,
		"measures": measures.duplicate(),
		"fight_families": _family_names(),
		"spells": _spell_names(), "talent_bonus": talent_bonus.duplicate(),
		"v3_used": v3_used, "v5_used": v5_used, "weapon": String(weapon),
	}


func _spell_names() -> Array[String]:
	var names: Array[String] = []
	for spell: StringName in spells:
		names.append(String(spell))
	return names


func _family_names() -> Array[String]:
	var names: Array[String] = []
	for family: StringName in fight_families:
		names.append(String(family))
	return names


## Reconstruit une run, ou renvoie null si la moindre donnée est incohérente.
static func from_dict(data: Dictionary) -> RunState:
	for key: String in ["stage", "room", "hp", "knowledge_level", "tree_hp", "tree_wave", "points_gained"]:
		if not CombatState.is_whole(data.get(key)):
			return null
	for key: String in ["order", "bonuses", "results"]:
		if not data.get(key) is Array:
			return null
	if not data.get("phase") is String or not data.get("seed") is String or not data.has("combat"):
		return null
	if not data.get("credited") is bool or not data.get("legacy_full") is bool or not data.get("measures") is Dictionary:
		return null
	if not data.get("fight_families") is Array:
		return null
	var r: RunState = RunState.new()
	r.phase = StringName(str(data["phase"]))
	r.stage = int(data["stage"])
	r.room = int(data["room"])
	r.hp = int(data["hp"])
	r.knowledge_level = int(data["knowledge_level"])
	r.seed = str(data["seed"]).to_int()
	r.tree_hp = int(data["tree_hp"])
	r.tree_wave = int(data["tree_wave"])
	if data.get("talent_bonus") is Dictionary:
		for key: Variant in data["talent_bonus"]:
			if CombatState.is_whole(data["talent_bonus"][key]):
				r.talent_bonus[str(key)] = int(data["talent_bonus"][key])
	if data.get("v3_used") is bool:
		r.v3_used = data["v3_used"]
	if data.get("v5_used") is bool:
		r.v5_used = data["v5_used"]
	if data.get("weapon") is String and StringName(str(data["weapon"])) in [&"baton", &"katana", &"naginata", &"maillet"]:
		r.weapon = StringName(str(data["weapon"]))
	r.points_gained = int(data["points_gained"])
	r.credited = bool(data["credited"])
	r.legacy_full = bool(data["legacy_full"])
	if r.tree_hp < 0 or r.tree_wave < 0 or r.points_gained < 0:
		return null
	for key: String in ["turns", "damage", "intents", "braise", "onde"]:
		var value: Variant = (data["measures"] as Dictionary).get(key)
		if not CombatState.is_whole(value) or int(value) < 0:
			return null
		r.measures[key] = int(value)
	if data.get("spells") is Array and (data["spells"] as Array).size() >= 2 \
			and (data["spells"] as Array).size() <= 3:
		r.spells.clear()
		for spell: Variant in data["spells"]:
			if spell is String and StringName(str(spell)) in SPELL_CHOICES and not StringName(str(spell)) in r.spells:
				r.spells.append(StringName(str(spell)))
		if r.spells.size() < 2:
			r.spells = [&"braise", &"onde"]
	for family: Variant in data["fight_families"]:
		if not family is String or not StringName(str(family)) in MetaFamilies.FAMILIES or StringName(str(family)) in r.fight_families:
			return null
		r.fight_families.append(StringName(str(family)))
	for id: Variant in data["order"]:
		if not id is String or not StringName(str(id)) in Dungeons.CHOICES or StringName(str(id)) in r.order:
			return null
		r.order.append(StringName(str(id)))
	if not r.phase in PHASES or r.stage < 0 or r.stage > 2 or r.knowledge_level < 0 or r.knowledge_level > 2:
		return null
	# L'ordre peut manquer seulement au hub de départ.
	if r.order.size() != 2 and not (r.order.is_empty() and r.phase == HUB and r.stage == 0):
		return null
	if r.room < 0 or r.room >= Dungeons.room_count(r.place()):
		return null
	if not _read_results(r, data["results"]) or not _read_bonuses(r, data["bonuses"]):
		return null
	# Les valeurs réglables peuvent avoir changé depuis la sauvegarde : on borne, on ne refuse pas.
	r.hp = mini(r.hp, r.hp_max())
	if r.hp < 0 or (r.hp == 0) != (r.phase == REPORT and not r.is_won()):
		return null
	if r.phase != COMBAT:
		return r if data["combat"] == null else null
	if not data["combat"] is Dictionary:
		return null
	r.combat = CombatState.from_dict(data["combat"])
	# Un combat fini a toujours déjà changé de phase dans la même sauvegarde.
	if r.combat == null or r.combat.is_over() or r.combat.scenario != Dungeons.scenario_id(r.place(), r.room) \
			or r.combat.bonus != r.active_bonus():
		return null
	return r


## Les résultats suivent exactement les salles déjà jouées, sans trou ni doublon.
static func _read_results(r: RunState, list: Array) -> bool:
	var steps: Array[Vector2i] = Dungeons.steps(r.order)
	var here: int = steps.find(Vector2i(r.stage, r.room))
	var played: int = here + (0 if r.phase in [HUB, COMBAT] else 1)
	if list.size() != played:
		return false
	for i: int in range(list.size()):
		var entry: Variant = list[i]
		if not entry is Dictionary:
			return false
		for key: String in ["stage", "room", "turns", "hp"]:
			if not CombatState.is_whole((entry as Dictionary).get(key)):
				return false
		if not entry.get("won") is bool or Vector2i(int(entry["stage"]), int(entry["room"])) != steps[i]:
			return false
		if not entry["won"] and (i < list.size() - 1 or r.phase != REPORT):
			return false
		r.results.append({"stage": int(entry["stage"]), "room": int(entry["room"]),
			"turns": int(entry["turns"]), "hp": int(entry["hp"]), "won": bool(entry["won"])})
	return r.phase != REPORT or not r.results[-1]["won"] or r.stage == 2


## Exactement un bonus par salle ou sortie franchie : ni oubli, ni doublon.
static func _read_bonuses(r: RunState, list: Array) -> bool:
	for entry: Variant in list:
		if not entry is Dictionary or not CombatState.is_whole((entry as Dictionary).get("stage")) or not entry.get("exit") is bool:
			return false
		var at_exit: bool = entry["exit"]
		if not entry.get("key") in (EXIT_CHOICES if at_exit else ROOM_CHOICES) or r.has_bonus(int(entry["stage"]), at_exit):
			return false
		if not is_due(r, int(entry["stage"]), at_exit):
			return false
		r.bonuses.append({"key": str(entry["key"]), "stage": int(entry["stage"]), "exit": at_exit})
	var due: int = 0
	for s: int in range(2):
		due += int(is_due(r, s, false)) + int(is_due(r, s, true))
	return list.size() == due


## Vrai si ce bonus doit déjà avoir été reçu à l'endroit où en est la run.
static func is_due(r: RunState, p_stage: int, at_exit: bool) -> bool:
	if p_stage < 0 or p_stage > 1:
		return false
	return r.stage > p_stage or (r.stage == p_stage and not at_exit and r.room >= 1)
