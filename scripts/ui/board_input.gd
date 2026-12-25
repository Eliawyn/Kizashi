extends Control
## Zone de saisie du plateau. N'écoute que la souris, réelle ou émulée depuis le toucher :
## un même contact ne peut donc jamais produire deux commandes.

signal touched(point: Vector2)
signal dragged(point: Vector2)
signal held(point: Vector2)
signal released(point: Vector2, was_held: bool)

const HOLD_TIME: float = 0.35

var _down: bool = false
var _held: bool = false
var _elapsed: float = 0.0
var _point: Vector2 = Vector2.ZERO


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	if not _down or _held:
		return
	_elapsed += delta
	if _elapsed >= HOLD_TIME:
		_held = true
		held.emit(_point)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_point = get_transform() * (event as InputEventMouseButton).position
		if event.pressed:
			_down = true
			_held = false
			_elapsed = 0.0
			touched.emit(_point)
		elif _down:
			_down = false
			released.emit(_point, _held)
		accept_event()
	elif event is InputEventMouseMotion and _down:
		_point = get_transform() * (event as InputEventMouseMotion).position
		dragged.emit(_point)
		if _held:
			held.emit(_point)
		accept_event()


func cancel_hold() -> void:
	_down = false
	_held = false
