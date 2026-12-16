class_name EnemyData
extends Resource
## An enemy type, as one data file (data/enemies/*.tres). The kind picks
## how it moves and attacks (rules in CombatState); the numbers and the
## look are tuned here.
##
## BRUTE    walks up to you and cycles plus, square, row, column around
##          you, only within its reach.
## ARCHER   keeps its distance, lines up with you and shoots the whole
##          row or column it faces. Rocks stop the arrow.
## CHARGER  lines up and charges in a straight line. Hits whoever is in
##          the way; slamming into a rock or wall hurts itself.
## BOMBER   keeps its distance and lobs a 3×3 bomb that lands two turns
##          later, so two bombs can be on the grid at once.

enum Kind { BRUTE, ARCHER, CHARGER, BOMBER }

@export var id: StringName
@export var display_name := ""
## One short line on how it attacks, shown when the fight starts.
@export var description := ""
@export var kind := Kind.BRUTE
@export var max_hp := 12
## Damage of each hit of its attack.
@export var damage := 3
## Tiles it walks per turn.
@export var steps := 2
## How far from it its attack can land (lines ignore it: rocks stop them).
@export var reach := 3

@export_group("Look")
@export var color := Color("#e0524a")
## &"diamond", &"triangle", &"square" or &"octagon".
@export var shape: StringName = &"diamond"
