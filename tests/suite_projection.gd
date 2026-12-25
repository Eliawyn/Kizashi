extends "res://tests/suite_base.gd"


func _transforms() -> Array[Transform2D]:
	return [
		Transform2D.IDENTITY,
		Transform2D(0.0, Vector2(120.5, -33.25)),
		IsoGrid.fit(Rect2(0, 90, 360, 330)),
		IsoGrid.fit(Rect2(0, 130, 390, 480)),
		IsoGrid.fit(Rect2(7, 160, 430, 540)),
		Transform2D(0.0, Vector2(2.7, 2.7), 0.0, Vector2(-40, 410)),
	]


func _all_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in range(IsoGrid.ROWS):
		for x: int in range(IsoGrid.COLS):
			cells.append(Vector2i(x, y))
	return cells


func test_63_cases_et_notation() -> void:
	equal(_all_cells().size(), 63, "nombre de cases")
	equal(at("A1"), Vector2i(0, 0), "A1")
	equal(IsoGrid.cell_name(Vector2i(6, 8)), "G9", "G9")
	equal(IsoGrid.manhattan(at("D8"), at("D2")), 6, "D8 vers D2")


func test_centres_de_reference() -> void:
	var expected: Dictionary = {
		"A1": Vector2(470, 115), "G1": Vector2(764, 289), "A9": Vector2(78, 347),
		"G9": Vector2(372, 521), "D2": Vector2(568, 231), "D3": Vector2(519, 260),
		"D5": Vector2(421, 318), "D8": Vector2(274, 405),
	}
	for name: String in expected:
		equal(IsoGrid.center(at(name)), expected[name], "centre de %s" % name)


func test_centres_projetes_puis_decodes() -> void:
	for board: Transform2D in _transforms():
		for cell: Vector2i in _all_cells():
			equal(IsoGrid.screen_to_cell(board, board * IsoGrid.center(cell)), cell, "aller-retour")


func test_quatre_points_interieurs() -> void:
	for board: Transform2D in _transforms():
		for cell: Vector2i in _all_cells():
			for corner: Vector2 in IsoGrid.diamond(cell, 0.985):
				equal(IsoGrid.screen_to_cell(board, board * corner), cell, "coin intérieur")


func test_aretes_communes_stables() -> void:
	for cell: Vector2i in _all_cells():
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var other: Vector2i = cell + dir
			if not IsoGrid.in_grid(other):
				continue
			# Le premier dans l'ordre de lecture est toujours `cell`.
			var middle: Vector2 = (IsoGrid.center(cell) + IsoGrid.center(other)) * 0.5
			equal(IsoGrid.local_to_cell(middle), cell, "arête %s" % IsoGrid.cell_name(cell))
	# Sommet partagé par quatre dalles.
	equal(IsoGrid.local_to_cell(IsoGrid.center(at("C3")) + Vector2(0, 29)), at("C3"), "sommet commun")


func test_bords_externes_inclus() -> void:
	equal(IsoGrid.local_to_cell(Vector2(470, 86)), at("A1"), "sommet haut")
	equal(IsoGrid.local_to_cell(Vector2(813, 289)), at("G1"), "sommet droit")
	equal(IsoGrid.local_to_cell(Vector2(372, 550)), at("G9"), "sommet bas")
	equal(IsoGrid.local_to_cell(Vector2(29, 347)), at("A9"), "sommet gauche")
	equal(IsoGrid.local_to_cell(Vector2(494.5, 100.5)), at("A1"), "milieu d'un bord externe")


func test_exterieur_jamais_rabattu() -> void:
	for p: Vector2 in [Vector2(5, 5), Vector2(840, 5), Vector2(5, 645), Vector2(840, 645),
			Vector2(470, 85.5), Vector2(28.5, 347), Vector2(813.5, 289), Vector2(-900, 4000)]:
		equal(IsoGrid.local_to_cell(p), IsoGrid.INVALID, "point extérieur %s" % p)


func test_paroi_du_socle_inerte() -> void:
	for x: int in range(7):
		var c: Vector2 = IsoGrid.center(Vector2i(x, 8))
		equal(IsoGrid.local_to_cell(c + Vector2(-24.5, 14.5 + 13.0)), IsoGrid.INVALID, "paroi sud")
	for y: int in range(9):
		var c: Vector2 = IsoGrid.center(Vector2i(6, y))
		equal(IsoGrid.local_to_cell(c + Vector2(24.5, 14.5 + 13.0)), IsoGrid.INVALID, "paroi est")


func test_dimensions_du_contour() -> void:
	var box: Rect2 = Rect2(IsoGrid.center(at("A1")), Vector2.ZERO)
	for cell: Vector2i in _all_cells():
		for p: Vector2 in IsoGrid.diamond(cell):
			box = box.expand(p)
	equal(box.size, Vector2(784, 464), "contour du sol")


func test_cadrage_uniforme_et_centre() -> void:
	for area: Rect2 in [Rect2(0, 90, 360, 330), Rect2(0, 100, 390, 500), Rect2(10, 0, 900, 200)]:
		var board: Transform2D = IsoGrid.fit(area)
		var ratio: float = minf(area.size.x / 844.0, area.size.y / 650.0)
		check(is_equal_approx(board.x.x, ratio) and is_equal_approx(board.y.y, ratio), "échelle")
		check((board * (IsoGrid.FRAME * 0.5)).is_equal_approx(area.get_center()), "centrage")


func test_ordre_de_profondeur() -> void:
	var rock: Vector2 = IsoGrid.center(at("E6"))
	check(IsoGrid.drawn_before(IsoGrid.center(at("E5")), 0, rock, 100), "acteur derrière le rocher")
	check(IsoGrid.drawn_before(rock, 100, IsoGrid.center(at("E7")), 0), "acteur devant le rocher")
	check(IsoGrid.drawn_before(IsoGrid.center(at("D7")), 9, rock, 1), "même Y : X croissant")
	check(IsoGrid.drawn_before(rock, 1, rock, 2), "même point : identifiant")
	check(not IsoGrid.drawn_before(rock, 2, rock, 1), "même point : identifiant, sens inverse")
