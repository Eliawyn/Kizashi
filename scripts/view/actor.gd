extends Node2D
## Élément posé sur le plateau. `position` est le point de contact et de tri ; tous les
## mouvements d'animation agissent sur l'enfant `body`, jamais sur ce point.

const Baked := preload("res://scripts/view/baked.gd")
const Catalog := preload("res://scripts/view/visual_catalog.gd")
const Painter := preload("res://scripts/view/painters/painter.gd")

var id: int = 0
var kind: StringName = &""
var cell: Vector2i = Vector2i.ZERO
var shown_hp: int = 0
var leaving: bool = false
var body: Node2D
var baked: Baked


func setup(p_id: int, p_kind: StringName, variant: int = 0) -> void:
	id = p_id
	kind = p_kind
	var painter: Painter = Catalog.make(kind)
	if "variant" in painter:
		painter.set("variant", variant)
	if p_kind == &"arbre_abime" and "hurt" in painter:
		painter.set("hurt", true)
	body = Node2D.new()
	add_child(body)
	baked = Baked.new(painter)
	body.add_child(baked)


func head_height() -> float:
	return baked.painter.head


## Oriente la silhouette vers un point du plateau, selon sa direction horizontale à l'écran.
func face(towards: Vector2) -> void:
	var dx: float = towards.x - position.x
	if absf(dx) < 1.0:
		return
	var wants_right: bool = dx > 0.0
	body.scale.x = 1.0 if wants_right == (kind in Catalog.FACES_RIGHT) else -1.0


func set_opacity(alpha: float) -> void:
	baked.set_effect(&"opacity", alpha)


## Point du plateau sur la silhouette dessinée ?
func covers(local: Vector2) -> bool:
	var p: Vector2 = local - position
	var h: float = head_height()
	return p.y <= 8.0 and p.y >= -h and absf(p.x) <= 34.0 * (1.0 - 0.35 * (-p.y / h))
