extends "res://scripts/view/painters/painter.gd"
## Rocher moussu à facettes. `variant` change la silhouette sans toucher à l'emprise.

var variant: int = 0


func _init() -> void:
	super()
	set_pigment(0.3, 0.12, 7.0)
	box = Rect2(-54, -56, 108, 78)
	head = 43.0


func _draw() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 40 + variant
	shadow(Vector2(2, 4), 39, 15)
	var flip: float = -1.0 if variant % 2 == 1 else 1.0
	var tall: float = 1.0 + 0.09 * (variant % 3)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(flip, tall) * 0.86)
	var body: PackedVector2Array = Ink.pts([-37, 5, -33, -13, -22, -29, -8, -41, 10, -43, 23, -32, 33, -15, 38, 4, 24, 13,
		2, 17, -20, 13])
	Ink.fill(self, body, Color("565a55"))
	Ink.fill_in(self, body, Ink.pts([-22, -29, -8, -41, 10, -43, 16, -31, 0, -22, -14, -20]), Color("a3a392"))
	Ink.fill_in(self, body, Ink.pts([-33, -13, -22, -29, -14, -20, -17, 0, -20, 13, -37, 5]), Color("7c8078"))
	Ink.fill_in(self, body, Ink.pts([-14, -20, 0, -22, 6, -4, 2, 17, -20, 13, -17, 0]), Color("666a63"))
	Ink.fill_in(self, body, Ink.pts([16, -31, 23, -32, 33, -15, 38, 4, 24, 13, 20, -8]), Color("3d423f"))
	var crack: Color = Color("262b2a")
	Ink.stroke(self, Ink.pts([-14, -20, -17, 0, -20, 12]), 1.8, 0.8, crack)
	Ink.stroke(self, Ink.pts([-22, -28, -14, -20, 0, -22, 16, -31, 20, -8, 24, 12]), 1.4, 1.2, crack)
	Ink.stroke(self, Ink.pts([0, -22, 6, -4, 2, 16]), 1.6, 0.8, crack)
	Ink.outline(self, body, 2.7, LINE)
	for i: int in range(16):
		var at: Vector2 = Vector2(rng.randf_range(-38, 34), rng.randf_range(3, 17))
		Ink.fill(self, Ink.blob(rng, at, rng.randf_range(3, 7), rng.randf_range(1.6, 3.2), 0.3, 7),
			[Color("5c6b2a"), Color("7c8a35"), Color("9aa548")][i % 3])
	for i: int in range(7):
		var at: Vector2 = Vector2(rng.randf_range(-20, 12), rng.randf_range(-39, -28))
		Ink.fill_in(self, body, Ink.blob(rng, at, 6, 2.6, 0.3, 7), [Color("6f7d31"), Color("8f9b42")][i % 2])
	draw_set_transform(Vector2.ZERO)
