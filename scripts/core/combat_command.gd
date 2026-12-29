extends RefCounted
## Intention du joueur. `revision` la lie à l'état pour lequel elle a été préparée.

const CombatCommand := preload("res://scripts/core/combat_command.gd")
const IsoGrid := preload("res://scripts/core/iso_grid.gd")

const MOVE: StringName = &"pas"
const STAFF: StringName = &"baton"
const EMBER: StringName = &"braise"
const WAVE: StringName = &"onde"
const GUST: StringName = &"rafale"
const HOOK: StringName = &"grappin"
const MENHIR: StringName = &"menhir"
const RUBBLE: StringName = &"eboulis"
const BLAZE: StringName = &"brasier"
const SPORES: StringName = &"spores"
const FROST: StringName = &"givre"
const RAIN: StringName = &"averse"
const KATANA: StringName = &"katana"
const NAGINATA: StringName = &"naginata"
const MALLET: StringName = &"maillet"
const SPELLS: Array[StringName] = [EMBER, WAVE, GUST, HOOK, MENHIR, RUBBLE, BLAZE, SPORES, FROST, RAIN]
const WEAPONS: Array[StringName] = [STAFF, KATANA, NAGINATA, MALLET]
const ALL: Array[StringName] = [MOVE, STAFF, EMBER, WAVE]
const LOADOUT: Array[StringName] = [MOVE, STAFF]

var skill: StringName = MOVE
var cell: Vector2i = Vector2i.ZERO
var dest: Vector2i = IsoGrid.INVALID
var revision: int = 0


static func make(p_skill: StringName, p_cell: Vector2i, p_revision: int, p_dest: Vector2i = IsoGrid.INVALID) -> CombatCommand:
	var c: CombatCommand = CombatCommand.new()
	c.skill = p_skill
	c.cell = p_cell
	c.dest = p_dest
	c.revision = p_revision
	return c


static func label(p_skill: StringName) -> String:
	match p_skill:
		MOVE:
			return "Pas"
		STAFF:
			return "Bâton"
		EMBER:
			return "Braise"
		WAVE:
			return "Onde"
		GUST:
			return "Rafale"
		HOOK:
			return "Grappin"
		MENHIR:
			return "Menhir"
		RUBBLE:
			return "Éboulis"
		BLAZE:
			return "Brasier"
		SPORES:
			return "Spores"
		FROST:
			return "Givre"
		RAIN:
			return "Averse"
		KATANA:
			return "Katana"
		NAGINATA:
			return "Naginata"
		MALLET:
			return "Maillet"
	return ""


static func stamp(p_skill: StringName) -> String:
	if p_skill in [KATANA, NAGINATA, MALLET]:
		return "kizashi_e/weapon_%s.png" % String(p_skill)
	if p_skill in [MENHIR, RUBBLE, BLAZE, SPORES, FROST, RAIN]:
		return "kizashi_e/spell_%s.png" % String(p_skill)
	if p_skill == STAFF:
		return "shared/spell_baton.png"
	return "shared/spell_%s.png" % String(p_skill)
