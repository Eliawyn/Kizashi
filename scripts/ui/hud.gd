extends Control
## Commandes et textes. N'effectue aucun calcul de combat : le contrôleur lui donne tout.

signal skill_pressed(skill: StringName)
signal cancel_pressed
signal confirm_pressed
signal end_pressed
signal restart_pressed
signal menu_pressed
signal skip_guide_pressed

const InkButton := preload("res://scripts/ui/ink_button.gd")
const StatusStrip := preload("res://scripts/ui/status_strip.gd")
const Fonts := preload("res://scripts/ui/ui_theme.gd")
const Palette := preload("res://scripts/view/palette.gd")
const CombatCommand := preload("res://scripts/core/combat_command.gd")

const MARGIN: float = 8.0
const MAX_WIDTH: float = 520.0
const COMPACT_HEIGHT: float = 740.0

var status: StatusStrip
var skill_buttons: Dictionary = {}
var end_button: InkButton
var cancel_button: InkButton
var confirm_button: InkButton
var restart_button: InkButton
var menu_button: InkButton
var skip_button: InkButton
var title: Label
var body: Label
var place: Label

var _top: VBoxContainer
var _bottom: VBoxContainer
var _title_row: HBoxContainer
var _message: PanelContainer
var _actions: HBoxContainer
var _title_size: int = 17


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_top()
	_build_bottom()


func _build_top() -> void:
	_top = VBoxContainer.new()
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top.add_theme_constant_override("separation", 4)
	add_child(_top)
	_title_row = HBoxContainer.new()
	_title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_row.alignment = BoxContainer.ALIGNMENT_END
	_title_row.add_theme_constant_override("separation", 6)
	_top.add_child(_title_row)
	restart_button = _button("", InkButton.PLAIN, Vector2(44, 44), restart_pressed)
	restart_button.icon_kind = &"rejouer"
	menu_button = _button("", InkButton.PLAIN, Vector2(44, 44), menu_pressed)
	menu_button.icon_kind = &"menu"
	for b: InkButton in [restart_button, menu_button]:
		b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_title_row.add_child(b)
	status = StatusStrip.new()
	_top.add_child(status)
	place = Fonts.label("", 13)
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_top.add_child(place)


func _build_bottom() -> void:
	_bottom = VBoxContainer.new()
	_bottom.mouse_filter = Control.MOUSE_FILTER_STOP
	_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_bottom)
	_message = PanelContainer.new()
	var paper: StyleBoxFlat = Fonts.box(Color(Palette.PAPER, 0.93), Palette.RED, 0, 4)
	paper.border_width_left = 4
	paper.content_margin_left = 12
	paper.content_margin_top = 5
	paper.content_margin_bottom = 5
	_message.add_theme_stylebox_override("panel", paper)
	_bottom.add_child(_message)
	var row: HBoxContainer = HBoxContainer.new()
	_message.add_child(row)
	var texts: VBoxContainer = VBoxContainer.new()
	texts.add_theme_constant_override("separation", 1)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	title = Fonts.label("", 16, true)
	title.clip_text = true
	title.resized.connect(_fit_title)
	texts.add_child(title)
	body = Fonts.label("", 13)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.clip_text = true
	texts.add_child(body)
	skip_button = _button("Passer", InkButton.PLAIN, Vector2(72, 44), skip_guide_pressed)
	skip_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(skip_button)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 6)
	_bottom.add_child(_actions)
	set_skills(CombatCommand.ALL)
	end_button = InkButton.make("Fin du tour", InkButton.BRUSH, Vector2(98, 64), &"fin")
	end_button.font_size = 18
	end_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end_button.size_flags_stretch_ratio = 1.65
	end_button.pressed.connect(end_pressed.emit)
	_actions.add_child(end_button)
	var choice: HBoxContainer = HBoxContainer.new()
	choice.add_theme_constant_override("separation", 8)
	_bottom.add_child(choice)
	cancel_button = _button("Annuler", InkButton.PLAIN, Vector2(96, 46), cancel_pressed)
	confirm_button = _button("Confirmer", InkButton.PRIMARY, Vector2(96, 46), confirm_pressed)
	for b: InkButton in [cancel_button, confirm_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.add_child(b)
	confirm_button.size_flags_stretch_ratio = 1.5


## Pas, Bâton, puis les deux sorts équipés. L'ordre reste celui de la barre.
func set_skills(spells: Array[StringName], weapon: StringName = CombatCommand.STAFF) -> void:
	for skill: StringName in skill_buttons:
		skill_buttons[skill].queue_free()
	skill_buttons.clear()
	var shown: Array[StringName] = [CombatCommand.MOVE, weapon if weapon != &"" else CombatCommand.STAFF]
	for spell: StringName in spells:
		if spell in CombatCommand.SPELLS and not spell in shown:
			shown.append(spell)
	var insert_at: int = 0
	for skill: StringName in shown:
		var b: InkButton = InkButton.make(CombatCommand.label(skill), InkButton.CARD, Vector2(44, 64), skill)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(skill_pressed.emit.bind(skill))
		skill_buttons[skill] = b
		_actions.add_child(b)
		_actions.move_child(b, insert_at)
		insert_at += 1


func _button(caption: String, style: StringName, min_size: Vector2, target: Signal) -> InkButton:
	var b: InkButton = InkButton.make(caption, style, min_size)
	b.pressed.connect(target.emit)
	return b


func all_buttons() -> Array[InkButton]:
	var list: Array[InkButton] = [end_button, cancel_button, confirm_button, restart_button, menu_button, skip_button]
	for skill: StringName in skill_buttons:
		list.append(skill_buttons[skill])
	return list


static func is_compact(area: Vector2) -> bool:
	return area.y < COMPACT_HEIGHT


## Adapte les panneaux à la zone sûre et renvoie l'espace restant pour le plateau.
func arrange(area: Vector2, insets: Vector4, pixel_ratio: float) -> Rect2:
	var compact: bool = is_compact(area)
	var side: float = maxf(MARGIN, (area.x - MAX_WIDTH) * 0.5)
	_title_row.custom_minimum_size.y = 44.0 if compact else 66.0
	_message.custom_minimum_size.y = 106.0 if compact else 120.0
	body.add_theme_font_size_override("font_size", 13 if compact else 14)
	_title_size = 15 if compact else 18
	_fit_title()
	for b: Control in _actions.get_children():
		b.custom_minimum_size.y = 60.0 if compact else (78.0 if area.y < 820.0 else 96.0)
	_bottom.add_theme_constant_override("separation", 5 if compact else 8)
	_top.offset_left = side + insets.x
	_top.offset_right = -side - insets.z
	_top.offset_top = insets.y + (4.0 if compact else 8.0)
	_top.offset_bottom = _top.offset_top + _top.get_combined_minimum_size().y
	_bottom.offset_left = side + insets.x
	_bottom.offset_right = -side - insets.z
	_bottom.offset_bottom = -insets.w - (5.0 if compact else 10.0)
	_bottom.offset_top = _bottom.offset_bottom - _bottom.get_combined_minimum_size().y
	for b: InkButton in all_buttons():
		b.set_pixel_ratio(pixel_ratio)
	var y0: float = _top.offset_bottom + 2.0
	var y1: float = area.y + _bottom.offset_top - 2.0
	return Rect2(insets.x, y0, area.x - insets.x - insets.z, y1 - y0)


func bottom_rect() -> Rect2:
	return _bottom.get_global_rect()


func message_rect() -> Rect2:
	return _message.get_global_rect()


func say(entry: Dictionary) -> void:
	title.text = entry["title"]
	body.text = entry["body"]
	_fit_title()


## Le titre porte la cible et sa coordonnée : il rétrécit plutôt que d'être coupé.
func _fit_title() -> void:
	var fitted: int = _title_size
	while fitted > 11 and title.size.x > 1.0 and Fonts.display_font().get_string_size(
			title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x > title.size.x - 2.0:
		fitted -= 1
	title.add_theme_font_size_override("font_size", fitted)
