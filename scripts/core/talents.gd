extends RefCounted
## Arbre permanent : 27 nœuds, budget actif, prérequis et effets de combat.

const Talents := preload("res://scripts/core/talents.gd")
const MetaState := preload("res://scripts/core/meta_state.gd")
const CombatState := preload("res://scripts/core/combat_state.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")

const BRANCHES: Array[String] = ["vitalite", "puissance", "mobilite", "impact", "sorts"]
const IDS: Array[String] = [
	"V1", "V2", "V3", "V4", "V5",
	"P1", "P2", "P3", "P4", "P5",
	"M1", "M2", "M3", "M4", "M5",
	"I1", "I2", "I3", "I4", "I5", "I6",
	"S1", "S2", "S3", "S4", "S5", "S6",
]

## Chaque nœud : nom, branche, coût, max, prérequis {all, any}, effet, icône.
const NODES: Dictionary = {
	"V1": {"name": "Souffle", "branch": "vitalite", "cost": 1, "max": 3, "all": [], "any": [],
		"effect": "+2 PV maximum par niveau", "icon": "mastery/tree.png"},
	"V2": {"name": "Peau de pierre", "branch": "vitalite", "cost": 2, "max": 1, "all": ["V1"], "any": [],
		"effect": "2 boucliers en début de combat", "icon": "mastery/tree.png"},
	"V3": {"name": "Second souffle", "branch": "vitalite", "cost": 2, "max": 1, "all": [], "any": [],
		"need_level": {"V1": 2}, "effect": "Récupérer 2 PV après une salle gagnée, une fois", "icon": "mastery/tree.png"},
	"V4": {"name": "Instinct de survie", "branch": "vitalite", "cost": 2, "max": 1, "all": ["V2"], "any": [],
		"effect": "Sous 30 % PV, 3 boucliers une fois par combat", "icon": "mastery/tree.png"},
	"V5": {"name": "Résilience", "branch": "vitalite", "cost": 3, "max": 1, "all": ["V3", "V4"], "any": [],
		"effect": "Survivre une fois par run à 1 PV", "icon": "mastery/tree.png"},
	"P1": {"name": "Maîtrise du Bâton", "branch": "puissance", "cost": 1, "max": 1, "all": [], "any": [],
		"effect": "+1 au premier Bâton du tour", "icon": "shared/spell_baton.png"},
	"P2": {"name": "Affinité magique", "branch": "puissance", "cost": 2, "max": 1, "all": [], "any": [],
		"effect": "+1 au premier sort magique offensif du tour", "icon": "shared/spell_braise.png"},
	"P3": {"name": "Opportuniste", "branch": "puissance", "cost": 2, "max": 1, "all": [], "any": ["P1", "P2"],
		"effect": "+1 sur une cible sous 50 % PV, une fois par tour", "icon": "shared/spell_baton.png"},
	"P4": {"name": "Vol de vie", "branch": "puissance", "cost": 3, "max": 1, "all": ["P3"], "any": [],
		"effect": "Soigne 1 PV si l'attaque retire au moins 3 PV, 3 fois par combat", "icon": "mastery/tree.png"},
	"P5": {"name": "Exécution", "branch": "puissance", "cost": 3, "max": 1, "all": ["P4"], "any": [],
		"effect": "+1 PA à la première élimination du tour, deux fois par combat", "icon": "mastery/tree.png"},
	"M1": {"name": "Pas léger", "branch": "mobilite", "cost": 2, "max": 1, "all": [], "any": [],
		"effect": "Les deux premières cases de Pas coûtent 1 PA", "icon": "shared/spell_pas.png"},
	"M2": {"name": "Élan", "branch": "mobilite", "cost": 1, "max": 1, "all": ["M1"], "any": [],
		"effect": "+1 portée de Grappin", "icon": "shared/spell_grappin.png"},
	"M3": {"name": "Acrobatie", "branch": "mobilite", "cost": 2, "max": 1, "all": ["M2"], "any": [],
		"effect": "Après un Grappin, la prochaine case de Pas est gratuite", "icon": "shared/spell_pas.png"},
	"M4": {"name": "Esquive", "branch": "mobilite", "cost": 2, "max": 1, "all": ["M1"], "any": [],
		"effect": "Après 2 PA de Pas, +1 bouclier jusqu'au prochain tour", "icon": "mastery/tree.png"},
	"M5": {"name": "Danse du vent", "branch": "mobilite", "cost": 3, "max": 1, "all": ["M3", "M4"], "any": [],
		"effect": "Une fois par combat, Pas gratuit de 1 ou 2 cases", "icon": "shared/spell_pas.png"},
	"I1": {"name": "Onde puissante", "branch": "impact", "cost": 2, "max": 1, "all": [], "any": [],
		"effect": "Onde pousse de 2", "icon": "shared/spell_onde.png"},
	"I2": {"name": "Onde longue", "branch": "impact", "cost": 1, "max": 1, "all": [], "any": [],
		"effect": "+1 portée d'Onde", "icon": "shared/spell_onde.png"},
	"I3": {"name": "Impact renforcé", "branch": "impact", "cost": 2, "max": 1, "all": ["I1"], "any": [],
		"effect": "+1 dégât par case bloquée", "icon": "shared/spell_onde.png"},
	"I4": {"name": "Ressac", "branch": "impact", "cost": 2, "max": 1, "all": ["I3"], "any": [],
		"effect": "+1 dégât à l'unité percutée", "icon": "shared/spell_onde.png"},
	"I5": {"name": "Bourrasque", "branch": "impact", "cost": 2, "max": 1, "all": ["I1"], "any": [],
		"effect": "Rafale décale de 1 ou 2 cases", "icon": "shared/spell_rafale.png"},
	"I6": {"name": "Fracture", "branch": "impact", "cost": 3, "max": 1, "all": ["I4", "I5"], "any": [],
		"effect": "Première collision du tour : retire jusqu'à 2 boucliers", "icon": "shared/spell_onde.png"},
	"S1": {"name": "Braise ardente", "branch": "sorts", "cost": 2, "max": 1, "all": [], "any": [],
		"effect": "Brûlure de 1 à la fin de la prochaine activation", "icon": "shared/spell_braise.png"},
	"S2": {"name": "Grappin renforcé", "branch": "sorts", "cost": 2, "max": 1, "all": [], "any": [],
		"effect": "Attraction maximale de 5 cases", "icon": "shared/spell_grappin.png"},
	"S3": {"name": "Prise brutale", "branch": "sorts", "cost": 2, "max": 1, "all": ["S2"], "any": [],
		"effect": "Au contact après Grappin, +1 au prochain Bâton", "icon": "shared/spell_baton.png"},
	"S4": {"name": "Vapeur protectrice", "branch": "sorts", "cost": 2, "max": 1, "all": [], "any": [],
		"effect": "Créer de la vapeur confère 2 boucliers, une fois par tour", "icon": "shared/spell_onde.png"},
	"S5": {"name": "Maîtrise élémentaire", "branch": "sorts", "cost": 2, "max": 1, "all": ["S4"], "any": [],
		"effect": "Une fois par combat, Braise ou Onde au sol coûte 1 PA", "icon": "shared/spell_braise.png"},
	"S6": {"name": "Polyvalence", "branch": "sorts", "cost": 4, "max": 1, "all": [], "any": [],
		"need_branch": 4, "effect": "Troisième emplacement de sort", "icon": "mastery/tree.png"},
}


static func node(id: String) -> Dictionary:
	return NODES.get(id, {})


static func acquired(meta: MetaState, id: String) -> int:
	return int(meta.levels.get(id, 0))


static func equipped(meta: MetaState, id: String) -> int:
	return int(meta.equipped.get(id, 0))


static func cost_of(id: String, next_level: int) -> int:
	var data: Dictionary = node(id)
	if data.is_empty():
		return 99
	return int(data["cost"])


static func prereqs_met(meta: MetaState, id: String) -> bool:
	var data: Dictionary = node(id)
	if data.is_empty():
		return false
	if data.has("need_level"):
		for key: String in data["need_level"]:
			if acquired(meta, key) < int(data["need_level"][key]):
				return false
	for req: String in data.get("all", []):
		if acquired(meta, req) < 1:
			return false
	var any: Array = data.get("any", [])
	if not any.is_empty():
		var ok: bool = false
		for req: String in any:
			if acquired(meta, req) >= 1:
				ok = true
		if not ok:
			return false
	if int(data.get("need_branch", 0)) > 0:
		var count: int = 0
		for other: String in IDS:
			if other != id and str(node(other).get("branch", "")) == str(data["branch"]) and acquired(meta, other) > 0:
				count += 1
		if count < int(data["need_branch"]):
			return false
	return true


static func can_buy(meta: MetaState, id: String) -> bool:
	var data: Dictionary = node(id)
	if data.is_empty() or not prereqs_met(meta, id):
		return false
	var level: int = acquired(meta, id)
	if level >= int(data["max"]):
		return false
	return meta.points >= cost_of(id, level + 1)


static func buy(meta: MetaState, id: String) -> bool:
	if not can_buy(meta, id):
		return false
	meta.points -= cost_of(id, acquired(meta, id) + 1)
	meta.levels[id] = acquired(meta, id) + 1
	if equipped(meta, id) == 0 and budget_used(meta) + cost_of(id, 1) <= meta.budget:
		meta.equipped[id] = 1
	elif equipped(meta, id) > 0:
		meta.equipped[id] = mini(acquired(meta, id), equipped(meta, id) + 1)
	_sync_legacy(meta)
	return true


static func budget_used(meta: MetaState) -> int:
	var total: int = 0
	for id: String in IDS:
		total += equipped(meta, id) * cost_of(id, 1)
	return total


static func can_equip(meta: MetaState, id: String, level: int, ignore_budget: bool = false) -> bool:
	if acquired(meta, id) < level or level < 0:
		return false
	if level == 0:
		return true
	var used: int = budget_used(meta) - equipped(meta, id) * cost_of(id, 1) + level * cost_of(id, 1)
	return ignore_budget or used <= meta.budget


static func equip(meta: MetaState, id: String, level: int, ignore_budget: bool = false) -> bool:
	if not can_equip(meta, id, level, ignore_budget):
		return false
	if level <= 0:
		meta.equipped.erase(id)
	else:
		meta.equipped[id] = level
	_sync_legacy(meta)
	return true


static func reset_loadout(meta: MetaState) -> void:
	meta.equipped.clear()
	_sync_legacy(meta)


static func apply_profile(meta: MetaState, profile: String) -> void:
	reset_loadout(meta)
	var wanted: Dictionary = {}
	match profile:
		"impacts":
			wanted = {"I1": 1, "I3": 1, "I4": 1, "I5": 1}
		"vol":
			wanted = {"P1": 1, "P2": 1, "P3": 1, "P4": 1}
		"mobilite":
			wanted = {"M1": 1, "M3": 1, "M4": 1, "S2": 1}
		"survie":
			wanted = {"V1": 3, "V2": 1, "V3": 1, "P1": 1}
		"elements":
			wanted = {"S1": 1, "P2": 1, "S4": 1, "S5": 1}
		"tout":
			for id: String in IDS:
				wanted[id] = acquired(meta, id)
	for id: String in wanted:
		if acquired(meta, id) >= int(wanted[id]):
			equip(meta, id, int(wanted[id]), true)


static func combat_bonus(meta: MetaState, spells: Array[StringName]) -> Dictionary:
	var bonus: Dictionary = {}
	if equipped(meta, "I1") > 0:
		bonus["wave_push"] = 1
	if equipped(meta, "I2") > 0 and CombatCommand.WAVE in spells:
		bonus["wave_range"] = 1
	if equipped(meta, "I3") > 0:
		bonus["impact_bonus"] = 1
	if equipped(meta, "I4") > 0:
		bonus["splash_bonus"] = 1
	if equipped(meta, "I5") > 0:
		bonus["gust_push"] = 1
	if equipped(meta, "I6") > 0:
		bonus["fracture"] = 1
	if equipped(meta, "M2") > 0:
		bonus["hook_range"] = 1
	if equipped(meta, "S2") > 0:
		bonus["hook_pull"] = 2
	for id: String in ["V2", "V4", "P1", "P2", "P3", "P4", "P5", "M1", "M3", "M4", "M5", "S1", "S3", "S4", "S5", "S6"]:
		if equipped(meta, id) > 0:
			bonus[id.to_lower()] = equipped(meta, id)
	return bonus


static func hero_hp_bonus(meta: MetaState) -> int:
	return equipped(meta, "V1") * regles.node_hero_hp


static func migrate_legacy(meta: MetaState) -> void:
	if meta.has_node(MetaState.NODE_COMMON) and acquired(meta, "V1") == 0:
		meta.levels["V1"] = 1
		meta.equipped["V1"] = 1
	if meta.has_node(MetaState.NODE_PERSONAL) and acquired(meta, "I2") == 0:
		meta.levels["I2"] = 1
		meta.equipped["I2"] = 1
	_sync_legacy(meta)


static func _sync_legacy(meta: MetaState) -> void:
	meta.nodes.clear()
	if acquired(meta, "V1") > 0:
		meta.nodes.append(MetaState.NODE_COMMON)
	if acquired(meta, "I2") > 0:
		meta.nodes.append(MetaState.NODE_PERSONAL)


static func ineffective(id: String, spells: Array[StringName]) -> String:
	match id:
		"I1", "I2", "I3":
			return "" if CombatCommand.WAVE in spells else "Onde n'est pas équipée."
		"I5":
			return "" if CombatCommand.GUST in spells else "Rafale n'est pas équipée."
		"M2", "S2", "S3":
			return "" if CombatCommand.HOOK in spells else "Grappin n'est pas équipé."
		"S1":
			return "" if CombatCommand.EMBER in spells else "Braise n'est pas équipée."
		"S4", "S5":
			if CombatCommand.EMBER in spells or CombatCommand.WAVE in spells:
				return ""
			return "Aucun sort élémentaire équipé."
	return ""
