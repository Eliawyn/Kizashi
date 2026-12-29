extends RefCounted
## Arbre permanent en cinq onglets : achats, prérequis et effets de combat.

const Talents := preload("res://scripts/core/talents.gd")
const MetaState := preload("res://scripts/core/meta_state.gd")
const CombatState := preload("res://scripts/core/combat_state.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")

const BRANCHES: Array[String] = ["heros", "sorts", "mobilite", "support", "corps"]
const TABS: Dictionary = {
	"heros": "Héros", "sorts": "Sorts", "mobilite": "Mobilité",
	"support": "Support", "corps": "Corps à corps",
}
const IDS: Array[String] = [
	"V1", "H1", "H2", "V2", "V4", "V5", "P3", "P5",
	"P2", "I2", "I1", "I3", "I4", "I5", "I6", "S1", "S2", "T1", "T2", "T3", "T4", "S5", "S6",
	"M1", "M2", "M3", "M4", "M5",
	"V3", "A0", "P4", "A1", "A2", "A3", "S4",
	"W0", "P1", "W1", "W2", "W3", "S3", "W4",
]
const S6_POOL: Array[String] = ["P2", "I2", "I1", "S1", "S2", "T1", "T2", "T3"]

## Chaque nœud : nom, onglet, coût, max, prérequis, effet, icône. `active` 0 = licence.
const NODES: Dictionary = {
	"V1": {"name": "Souffle", "branch": "heros", "cost": 1, "max": 3, "all": [], "any": [],
		"effect": "+6 PV maximum par niveau", "icon": "kizashi_e/node_vie.png"},
	"H1": {"name": "Attaque", "branch": "heros", "cost": 1, "max": 1, "all": [], "any": [],
		"effect": "+2 à la première cible d'une attaque directe du tour", "icon": "kizashi_e/node_attaque.png"},
	"H2": {"name": "Défense", "branch": "heros", "cost": 1, "max": 1, "all": [], "any": [],
		"effect": "Réduit de 2 le premier coup direct reçu par manche", "icon": "kizashi_e/node_defense.png"},
	"V2": {"name": "Peau de pierre", "branch": "heros", "cost": 2, "max": 1, "all": ["V1", "H2"], "any": [],
		"effect": "6 de bouclier au début du combat", "icon": "kizashi_e/status_bouclier.png"},
	"V4": {"name": "Instinct de survie", "branch": "heros", "cost": 2, "max": 1, "all": ["V2"], "any": [],
		"effect": "Une fois par combat, +9 bouclier sous 30 % des PV", "icon": "kizashi_e/node_vie.png"},
	"V5": {"name": "Résilience", "branch": "heros", "cost": 3, "max": 1, "all": ["V4"], "any": [],
		"need_level": {"V1": 3}, "effect": "Une fois par run, survivre à 1 PV et recevoir 9 boucliers",
		"icon": "kizashi_e/node_vie.png"},
	"P3": {"name": "Opportuniste", "branch": "heros", "cost": 2, "max": 1, "all": ["H1"], "any": [],
		"effect": "+3 sur une cible déjà sous 50 % PV, une fois par tour", "icon": "kizashi_e/node_attaque.png"},
	"P5": {"name": "Exécution", "branch": "heros", "cost": 3, "max": 1, "all": ["P3", "V2"], "any": [],
		"effect": "Premier ennemi éliminé directement du tour, +1 PA, deux fois par combat",
		"icon": "kizashi_e/node_attaque.png"},
	"P2": {"name": "Affinité magique", "branch": "sorts", "cost": 2, "max": 1, "all": [], "any": [],
		"effect": "+3 sur une seule cible du premier sort magique direct du tour", "icon": "shared/spell_braise.png"},
	"I2": {"name": "Onde longue", "branch": "sorts", "cost": 1, "max": 1, "all": [], "any": [],
		"effect": "Onde +1 portée", "icon": "shared/spell_onde.png"},
	"I1": {"name": "Onde puissante", "branch": "sorts", "cost": 2, "max": 1, "all": ["I2"], "any": [],
		"effect": "Poussée de 2", "icon": "shared/spell_onde.png"},
	"I3": {"name": "Impact renforcé", "branch": "sorts", "cost": 2, "max": 1, "all": ["I1"], "any": [],
		"effect": "+3 par case bloquée sur la cible poussée", "icon": "kizashi_e/node_impact.png"},
	"I4": {"name": "Ressac", "branch": "sorts", "cost": 2, "max": 1, "all": ["I3"], "any": [],
		"effect": "+3 fixes à l'unité percutée", "icon": "kizashi_e/node_impact.png"},
	"I5": {"name": "Bourrasque", "branch": "sorts", "cost": 2, "max": 1, "all": ["I1"], "any": [],
		"effect": "Rafale déplace de 1 ou 2 au choix", "icon": "shared/spell_rafale.png"},
	"I6": {"name": "Fracture", "branch": "sorts", "cost": 3, "max": 1, "all": ["I4", "I5"], "any": [],
		"effect": "Première collision du tour, retire jusqu'à 6 de bouclier avant impact",
		"icon": "shared/spell_onde.png"},
	"S1": {"name": "Braise ardente", "branch": "sorts", "cost": 2, "max": 1, "all": ["P2"], "any": [],
		"effect": "Braise applique Brûlure à une unité blessée", "icon": "kizashi_e/status_brulure.png"},
	"S2": {"name": "Grappin renforcé", "branch": "sorts", "cost": 2, "max": 1, "all": [], "any": [],
		"effect": "Attraction de 5 maximum", "icon": "shared/spell_grappin.png"},
	"T1": {"name": "Racines", "branch": "sorts", "cost": 1, "max": 1, "all": [], "any": [],
		"effect": "Les arbres créés par l'héroïne gagnent 3 PV", "icon": "kizashi_e/terrain_arbre.png"},
	"T2": {"name": "Canopée", "branch": "sorts", "cost": 2, "max": 1, "all": ["T1", "I2"], "any": [],
		"effect": "Averse +1 portée", "icon": "kizashi_e/spell_averse.png"},
	"T3": {"name": "Mycélium", "branch": "sorts", "cost": 2, "max": 1, "all": ["T1"], "any": [],
		"effect": "Poison de Spores dure une activation de plus", "icon": "kizashi_e/spell_spores.png"},
	"T4": {"name": "Frimas", "branch": "sorts", "cost": 2, "max": 1, "all": ["T2", "T3"], "any": [],
		"effect": "Givre inflige 3 dégâts directs supplémentaires au centre", "icon": "kizashi_e/spell_givre.png"},
	"S5": {"name": "Maîtrise élémentaire", "branch": "sorts", "cost": 2, "max": 1, "all": ["P2", "I2"], "any": [],
		"effect": "Premier lancement au sol de Braise ou Onde par combat à 1 PA", "icon": "shared/spell_braise.png"},
	"S6": {"name": "Polyvalence", "branch": "sorts", "cost": 4, "max": 1, "all": [], "any": [],
		"need_among": 4, "effect": "Troisième sort distinct sans PA supplémentaire", "icon": "kizashi_e/tab_sorts.png"},
	"M1": {"name": "Pas léger", "branch": "mobilite", "cost": 2, "max": 1, "all": [], "any": [],
		"effect": "Deux premières cases normales du tour pour 1 PA", "icon": "shared/spell_pas.png"},
	"M2": {"name": "Élan", "branch": "mobilite", "cost": 1, "max": 1, "all": ["M1"], "any": [],
		"effect": "Grappin +1 portée", "icon": "shared/spell_grappin.png"},
	"M3": {"name": "Acrobatie", "branch": "mobilite", "cost": 2, "max": 1, "all": ["M2"], "any": [],
		"effect": "Prochaine case de Pas gratuite après Grappin valide, une fois par tour",
		"icon": "shared/spell_pas.png"},
	"M4": {"name": "Esquive", "branch": "mobilite", "cost": 2, "max": 1, "all": ["M1"], "any": [],
		"effect": "Après 2 PA de marche volontaire, +3 bouclier jusqu'au prochain tour",
		"icon": "kizashi_e/status_bouclier.png"},
	"M5": {"name": "Danse du vent", "branch": "mobilite", "cost": 3, "max": 1, "all": ["M3", "M4"], "any": [],
		"effect": "Déplacement manuel gratuit de 1–2 cases une fois par combat", "icon": "shared/spell_pas.png"},
	"V3": {"name": "Second souffle", "branch": "support", "cost": 2, "max": 1, "all": [], "any": [],
		"effect": "+6 PV après victoire de salle, une seule fois", "icon": "kizashi_e/node_vie.png"},
	"A0": {"name": "Parade", "branch": "support", "cost": 1, "max": 1, "all": [], "any": [],
		"effect": "+2 de bouclier au premier coup d'arme réussi du combat", "icon": "kizashi_e/status_bouclier.png"},
	"P4": {"name": "Vol de vie", "branch": "support", "cost": 3, "max": 1, "all": ["V3"], "any": [],
		"exclude": "A1", "effect": "2 dégâts directs réellement retirés rendent 1 PV",
		"icon": "kizashi_e/status_vol_de_vie.png"},
	"A1": {"name": "Armure", "branch": "support", "cost": 3, "max": 1, "all": ["A0"], "any": [],
		"exclude": "P4", "effect": "Active les trois combos et le plafond de 12",
		"icon": "kizashi_e/status_armure.png"},
	"A2": {"name": "Lamelles", "branch": "support", "cost": 2, "max": 1, "all": ["A1"], "any": [],
		"need_active": ["A1"], "effect": "Plafond d'armure 18, nécessite A1 actif",
		"icon": "kizashi_e/status_armure.png"},
	"A3": {"name": "Réparation", "branch": "support", "cost": 2, "max": 1, "all": ["A2", "V3"], "any": [],
		"need_active": ["A1"], "effect": "Première création d'arbre du combat, +2 armure en plus du combo",
		"icon": "kizashi_e/status_armure.png"},
	"S4": {"name": "Vapeur protectrice", "branch": "support", "cost": 2, "max": 1, "all": ["A0"], "any": [],
		"effect": "+6 bouclier à la première vapeur provoquée par l'héroïne par tour",
		"icon": "kizashi_e/terrain_vapeur.png"},
	"W0": {"name": "Bâton", "branch": "corps", "cost": 0, "max": 1, "all": [], "any": [],
		"active": 0, "effect": "Arme initiale, sélection gratuite", "icon": "shared/spell_baton.png"},
	"P1": {"name": "Maîtrise du Bâton", "branch": "corps", "cost": 1, "max": 1, "all": ["W0"], "any": [],
		"effect": "+3 au premier Bâton du tour", "icon": "shared/spell_baton.png"},
	"W1": {"name": "Katana", "branch": "corps", "cost": 1, "max": 1, "all": ["W0"], "any": [],
		"active": 0, "effect": "Licence permanente", "icon": "kizashi_e/weapon_katana.png"},
	"W2": {"name": "Naginata", "branch": "corps", "cost": 1, "max": 1, "all": ["W0"], "any": [],
		"active": 0, "effect": "Licence permanente", "icon": "kizashi_e/weapon_naginata.png"},
	"W3": {"name": "Maillet", "branch": "corps", "cost": 2, "max": 1, "all": ["W1", "W2"], "any": [],
		"active": 0, "effect": "Licence permanente", "icon": "kizashi_e/weapon_maillet.png"},
	"S3": {"name": "Prise brutale", "branch": "corps", "cost": 2, "max": 1, "all": ["P1", "W1"], "any": [],
		"effect": "+3 au prochain coup d'arme sur la cible ramenée au contact ce tour",
		"icon": "shared/spell_baton.png"},
	"W4": {"name": "Maîtrise des armes", "branch": "corps", "cost": 3, "max": 1, "all": ["W3", "S3"], "any": [],
		"effect": "+2 sur la cible principale du premier critique ou impact d'arme du tour",
		"icon": "kizashi_e/node_attaque.png"},
}


static func node(id: String) -> Dictionary:
	return NODES.get(id, {})


static func acquired(meta: MetaState, id: String) -> int:
	if id == "W0":
		return 1
	return int(meta.levels.get(id, 0))


static func equipped(meta: MetaState, id: String) -> int:
	if id == "W0":
		return 1
	return int(meta.equipped.get(id, 0))


static func cost_of(id: String, next_level: int) -> int:
	var data: Dictionary = node(id)
	if data.is_empty():
		return 99
	return int(data["cost"])


static func active_cost(id: String) -> int:
	var data: Dictionary = node(id)
	if data.is_empty() or int(data.get("active", data.get("cost", 0))) == 0:
		return 0
	return int(data["cost"])


static func rank_of(id: String) -> int:
	var data: Dictionary = node(id)
	if data.is_empty():
		return 0
	var rank: int = 1
	for req: String in data.get("all", []):
		rank = maxi(rank, rank_of(req) + 1)
	if data.has("need_level"):
		for key: String in data["need_level"]:
			rank = maxi(rank, rank_of(key) + 1)
	return rank


static func missing_links(meta: MetaState, id: String) -> Array[String]:
	var data: Dictionary = node(id)
	var missing: Array[String] = []
	if data.is_empty():
		return missing
	if data.has("need_level"):
		for key: String in data["need_level"]:
			if acquired(meta, key) < int(data["need_level"][key]):
				missing.append("%s niv. %d" % [key, int(data["need_level"][key])])
	for req: String in data.get("all", []):
		if acquired(meta, req) < 1:
			missing.append(req)
	var any: Array = data.get("any", [])
	if not any.is_empty():
		var ok: bool = false
		for req: String in any:
			if acquired(meta, str(req)) >= 1:
				ok = true
		if not ok:
			missing.append("au moins un parmi %s" % ", ".join(any))
	if int(data.get("need_among", 0)) > 0:
		var count: int = 0
		for other: String in S6_POOL:
			if acquired(meta, other) > 0:
				count += 1
		if count < int(data["need_among"]):
			missing.append("%d parmi %s" % [int(data["need_among"]), ", ".join(S6_POOL)])
	return missing


static func prereqs_met(meta: MetaState, id: String) -> bool:
	return missing_links(meta, id).is_empty() and not node(id).is_empty()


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
	if active_cost(id) == 0:
		meta.equipped[id] = acquired(meta, id)
	elif equipped(meta, id) == 0 and can_equip(meta, id, 1):
		meta.equipped[id] = 1
	elif equipped(meta, id) > 0:
		meta.equipped[id] = mini(acquired(meta, id), equipped(meta, id) + 1)
	_sync_legacy(meta)
	return true


static func spent_points(meta: MetaState) -> int:
	var total: int = 0
	for id: String in IDS:
		if id == "W0":
			continue
		total += acquired(meta, id) * cost_of(id, 1)
	return total


static func can_refund(meta: MetaState, id: String) -> bool:
	return id != "W0" and not node(id).is_empty() and acquired(meta, id) > 0


static func refund(meta: MetaState, id: String) -> bool:
	if not can_refund(meta, id):
		return false
	_refund_level(meta, id)
	_drop_invalid(meta)
	_sync_legacy(meta)
	return true


static func reset_all(meta: MetaState) -> void:
	meta.points += spent_points(meta)
	meta.levels.clear()
	reset_loadout(meta)


static func adjust_points(meta: MetaState, delta: int) -> void:
	meta.points = maxi(0, meta.points + delta)


static func _refund_level(meta: MetaState, id: String) -> void:
	var level: int = acquired(meta, id)
	if level <= 0 or id == "W0":
		return
	meta.points += cost_of(id, level)
	level -= 1
	if level <= 0:
		meta.levels.erase(id)
		meta.equipped.erase(id)
	else:
		meta.levels[id] = level
		if equipped(meta, id) > level:
			meta.equipped[id] = level


static func _drop_invalid(meta: MetaState) -> void:
	var changed: bool = true
	while changed:
		changed = false
		for id: String in IDS:
			if id == "W0" or acquired(meta, id) <= 0:
				continue
			if prereqs_met(meta, id):
				continue
			while acquired(meta, id) > 0:
				_refund_level(meta, id)
			changed = true


static func budget_used(meta: MetaState) -> int:
	var total: int = 0
	for id: String in IDS:
		total += equipped(meta, id) * active_cost(id)
	return total


static func can_equip(meta: MetaState, id: String, level: int, _ignore_budget: bool = false) -> bool:
	if acquired(meta, id) < level or level < 0:
		return false
	if level == 0:
		return true
	var other: String = str(node(id).get("exclude", ""))
	if other != "" and equipped(meta, other) > 0:
		return false
	return true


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
	meta.equipped["W0"] = 1
	_sync_legacy(meta)


static func apply_profile(meta: MetaState, profile: String) -> void:
	reset_loadout(meta)
	var wanted: Dictionary = {}
	match profile:
		"impacts":
			wanted = {"I2": 1, "I1": 1, "I3": 1, "I4": 1, "I5": 1}
		"vol":
			wanted = {"V3": 1, "P4": 1, "H1": 1, "P3": 1}
		"mobilite":
			wanted = {"M1": 1, "M3": 1, "M4": 1, "S2": 1}
		"survie":
			wanted = {"V1": 3, "H2": 1, "V2": 1, "V3": 1}
		"elements":
			wanted = {"S1": 1, "P2": 1, "S4": 1, "A0": 1}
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
		bonus["impact_bonus"] = 3
	if equipped(meta, "I4") > 0:
		bonus["splash_bonus"] = 3
	if equipped(meta, "I5") > 0:
		bonus["gust_push"] = 1
	if equipped(meta, "I6") > 0:
		bonus["fracture"] = 1
	if equipped(meta, "M2") > 0:
		bonus["hook_range"] = 1
	if equipped(meta, "S2") > 0:
		bonus["hook_pull"] = 2
	for id: String in ["V2", "V3", "V4", "P1", "P2", "P3", "P4", "P5", "M1", "M3", "M4", "M5",
			"S1", "S3", "S4", "S5", "S6", "H1", "H2", "A0", "A1", "A2", "A3", "T1", "T2", "T3", "T4", "W4"]:
		if equipped(meta, id) > 0:
			if id == "A2" and equipped(meta, "A1") == 0:
				continue
			if id == "A3" and equipped(meta, "A1") == 0:
				continue
			bonus[id.to_lower()] = equipped(meta, id)
	return bonus


static func hero_hp_bonus(meta: MetaState) -> int:
	return equipped(meta, "V1") * regles.node_hero_hp


static func selected_weapon(meta: MetaState) -> StringName:
	var weapon: StringName = StringName(str(meta.weapon))
	if weapon == &"katana" and acquired(meta, "W1") > 0:
		return weapon
	if weapon == &"naginata" and acquired(meta, "W2") > 0:
		return weapon
	if weapon == &"maillet" and acquired(meta, "W3") > 0:
		return weapon
	return &"baton"


static func migrate_legacy(meta: MetaState) -> void:
	if meta.has_node(MetaState.NODE_COMMON) and acquired(meta, "V1") == 0:
		meta.levels["V1"] = 1
		meta.equipped["V1"] = 1
	if meta.has_node(MetaState.NODE_PERSONAL) and acquired(meta, "I2") == 0:
		meta.levels["I2"] = 1
		meta.equipped["I2"] = 1
	if acquired(meta, "W0") == 0:
		meta.levels["W0"] = 1
		meta.equipped["W0"] = 1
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
		"T2":
			return "" if CombatCommand.RAIN in spells else "Averse n'est pas équipée."
		"T3":
			return "" if CombatCommand.SPORES in spells else "Spores n'est pas équipé."
		"T4":
			return "" if CombatCommand.FROST in spells else "Givre n'est pas équipé."
		"S4", "S5":
			if CombatCommand.EMBER in spells or CombatCommand.WAVE in spells:
				return ""
			return "Aucun sort élémentaire équipé."
		"A2", "A3":
			return "" if true else ""
	return ""


static func graph_issues() -> Array[String]:
	var issues: Array[String] = []
	for id: String in IDS:
		var data: Dictionary = node(id)
		if data.is_empty():
			issues.append("nœud manquant %s" % id)
			continue
		for req: String in data.get("all", []):
			if not req in IDS:
				issues.append("%s référence %s" % [id, req])
			elif rank_of(req) >= rank_of(id):
				issues.append("%s n'est pas sous %s" % [id, req])
		if data.has("need_level"):
			for key: String in data["need_level"]:
				if not key in IDS:
					issues.append("%s référence %s" % [id, key])
	return issues
