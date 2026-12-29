extends RefCounted
## Action unique d'un ennemi pour un tour. Les valeurs sont nettes, résistances comprises.

const SHOT: StringName = &"tir"
const CHARGE: StringName = &"charge"
const HEAL: StringName = &"soin"
const STRIKE: StringName = &"frappe"
const STEP: StringName = &"pas"
const WAIT: StringName = &"attente"
const PUSH: StringName = &"pousse"
const MARK: StringName = &"marque"
const SLAM: StringName = &"abat"
const SHIELD: StringName = &"bouclier"
const CROSS: StringName = &"croix"
const RING: StringName = &"anneau"
const FAN: StringName = &"eventail"
const FISSURE: StringName = &"fissure"
const HEAVY: StringName = &"lourd"
const INCENSE: StringName = &"encens"
const SEALED: StringName = &"scelle"
const SPARK: StringName = &"etincelle"
const SPORES: StringName = &"spores"
const JET: StringName = &"jet"
const EARTH: StringName = &"terre"
const SMASH: StringName = &"brise"

var unit_id: int = 0
var family: StringName = &""
var type: StringName = WAIT
var from: Vector2i = Vector2i.ZERO
## Case d'arrivée de l'unité elle-même.
var to: Vector2i = Vector2i.ZERO
var target_id: int = -1
var target_name: String = ""
var target_cell: Vector2i = Vector2i(-1, -1)
var amount: int = 0
## Cases menacées ou traversées, cible comprise.
var line: Array[Vector2i] = []
## Case où la cible sera repoussée, ou (-1, -1).
var push_to: Vector2i = Vector2i(-1, -1)
## Cases que cette action va marquer pour l'activation suivante.
var aimed: Array[Vector2i] = []
## Trajet d'un pas composé, case d'arrivée comprise.
var path: Array[Vector2i] = []
## Vrai si cette action consomme le délai de l'action spéciale.
var delayed: bool = false


func is_threat() -> bool:
	return type in [SHOT, CHARGE, STRIKE, PUSH, SLAM, CROSS, RING, FAN, FISSURE, HEAVY, INCENSE,
		SPARK, SPORES, JET, EARTH, SMASH]


## Frappe annoncée à un tour précédent : son danger est déjà connu de tous.
func is_posed() -> bool:
	return type in [SLAM, CROSS, RING, FAN, FISSURE, HEAVY]
