extends RefCounted
## Correspondance entre les types logiques et leurs visuels. Point unique à modifier pour
## remplacer un dessin : la simulation ne connaît que les clés.

const Painter := preload("res://scripts/view/painters/painter.gd")
const PAINTERS: Dictionary = {
	&"heroine": preload("res://scripts/view/painters/heroine.gd"),
	&"bec": preload("res://scripts/view/painters/bec.gd"),
	&"cloche": preload("res://scripts/view/painters/cloche.gd"),
	&"encensoir": preload("res://scripts/view/painters/encensoir.gd"),
	&"crabe": preload("res://scripts/view/painters/crabe.gd"),
	&"heron": preload("res://scripts/view/painters/heron.gd"),
	&"lotus": preload("res://scripts/view/painters/lotus.gd"),
	&"gardien": preload("res://scripts/view/painters/gardien.gd"),
	&"objectif": preload("res://scripts/view/painters/objectif.gd"),
	&"rocher": preload("res://scripts/view/painters/rocher.gd"),
	&"feu": preload("res://scripts/view/painters/flamme.gd"),
	&"eau": preload("res://scripts/view/painters/flaque.gd"),
	&"vapeur": preload("res://scripts/view/painters/vapeur.gd"),
	&"arbre": preload("res://scripts/view/painters/arbre.gd"),
	&"arbre_abime": preload("res://scripts/view/painters/arbre.gd"),
}
## Visuels dessinés tournés vers la droite de l'écran ; les autres regardent à gauche.
const FACES_RIGHT: Array[StringName] = [&"heroine"]


static func make(kind: StringName) -> Painter:
	var script: GDScript = PAINTERS.get(kind, PAINTERS[&"rocher"])
	return script.new()
