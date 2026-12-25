extends Control
## Carte modale : fin de combat, ou sauvegarde irrécupérable.

const InkButton := preload("res://scripts/ui/ink_button.gd")
const Fonts := preload("res://scripts/ui/ui_theme.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Art := preload("res://scripts/view/art.gd")

var primary: InkButton
var secondary: InkButton

var _title: Label
var _text: Label
var _art: Control


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	var card: StyleBoxFlat = Fonts.box(Palette.PAPER, Palette.INK, 3, 10)
	card.set_content_margin_all(18)
	card.shadow_color = Color(0, 0, 0, 0.25)
	card.shadow_size = 14
	panel.add_theme_stylebox_override("panel", card)
	center.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_art = Control.new()
	_art.custom_minimum_size = Vector2(250, 0)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.hide()
	column.add_child(_art)
	_title = Fonts.label("", 34, true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_text = Fonts.label("", 15)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(250, 0)
	column.add_child(_text)
	primary = InkButton.make("Rejouer", InkButton.PRIMARY, Vector2(250, 50))
	column.add_child(primary)
	secondary = InkButton.make("Autre scénario", InkButton.PLAIN, Vector2(250, 46))
	column.add_child(secondary)


func present(title: String, text: String, color: Color, first: String, second: String) -> void:
	_title.text = title
	_title.add_theme_color_override("font_color", color)
	_text.text = text
	primary.caption = first
	secondary.caption = second
	secondary.visible = second != ""
	primary.refresh()
	secondary.refresh()
	_show_art(title == "Salle vaincue" or title == "Victoire")
	show()


func _show_art(victory: bool) -> void:
	for child: Node in _art.get_children():
		child.queue_free()
	if not victory or not Art.exists("victory/island.png"):
		_art.custom_minimum_size = Vector2(250, 0)
		_art.hide()
		return
	_art.custom_minimum_size = Vector2(250, 148)
	_art.show()
	var island: TextureRect = Art.picture("victory/island.png")
	island.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.add_child(island)
	if Art.exists("home/traveler.png"):
		var traveler: TextureRect = Art.picture("home/traveler.png")
		traveler.anchor_left = 0.02
		traveler.anchor_right = 0.38
		traveler.anchor_top = 0.18
		traveler.anchor_bottom = 0.92
		_art.add_child(traveler)
	if Art.exists("victory/broken_bec.png"):
		var bec: TextureRect = Art.picture("victory/broken_bec.png")
		bec.anchor_left = 0.48
		bec.anchor_right = 0.98
		bec.anchor_top = 0.28
		bec.anchor_bottom = 0.96
		_art.add_child(bec)
	if Art.exists("victory/ember.png"):
		var ember: TextureRect = Art.picture("victory/ember.png")
		ember.anchor_left = 0.62
		ember.anchor_right = 0.86
		ember.anchor_top = 0.0
		ember.anchor_bottom = 0.38
		_art.add_child(ember)
