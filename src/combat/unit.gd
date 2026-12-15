class_name Unit
extends RefCounted
## A fighter on the grid: position, health and movement points. Pure data.

var pos: Vector2i
var hp: int
var max_hp: int
var mp: int
var max_mp: int


func _init(p_pos: Vector2i = Vector2i.ZERO, p_max_hp: int = 10, p_max_mp: int = 3) -> void:
	pos = p_pos
	max_hp = p_max_hp
	hp = p_max_hp
	max_mp = p_max_mp
	mp = p_max_mp


func is_alive() -> bool:
	return hp > 0


func take_damage(amount: int) -> void:
	hp = maxi(0, hp - amount)


func to_dict() -> Dictionary:
	return {"pos": pos, "hp": hp, "max_hp": max_hp, "mp": mp, "max_mp": max_mp}


static func from_dict(data: Dictionary) -> Unit:
	var unit := Unit.new(data["pos"], data["max_hp"], data["max_mp"])
	unit.hp = data["hp"]
	unit.mp = data["mp"]
	return unit
