extends Control
## Menu de test : scénario, PA, connaissance, son et animations. Couvre l'écran et prend les touchers.

signal closed
signal scenario_chosen(scenario: StringName)
signal ap_chosen(ap: int)
signal knowledge_chosen(level: int)
signal guide_requested
signal settings_changed
signal motif_chosen(motif: StringName)
signal home_requested
signal talents_requested
signal budget_requested
signal replay_requested
signal reroll_requested
signal historical_requested

const InkButton := preload("res://scripts/ui/ink_button.gd")
const Fonts := preload("res://scripts/ui/ui_theme.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Scenarios := preload("res://scripts/core/scenarios.gd")
const Settings := preload("res://scripts/game/settings.gd")
const Regles := preload("res://data/regles.gd")
static var regles: Regles = load("res://data/regles.tres")

var buttons: Dictionary = {}
var close_button: InkButton

var _settings: Settings
var _list: VBoxContainer
var _margin: MarginContainer
var spawn_label: Label


func setup(settings: Settings) -> void:
	_settings = settings
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil: ColorRect = ColorRect.new()
	veil.color = Color(Palette.PAPER, 0.97)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_margin)
	var column: VBoxContainer = VBoxContainer.new()
	_margin.add_child(column)
	var head: HBoxContainer = HBoxContainer.new()
	column.add_child(head)
	var name_label: Label = Fonts.label("Menu de test", 22, true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	close_button = InkButton.make("Fermer", InkButton.PRIMARY, Vector2(96, 44))
	close_button.pressed.connect(closed.emit)
	head.add_child(close_button)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 5)
	scroll.add_child(_list)
	_fill()


func _fill() -> void:
	_heading("Scénario (relance le combat)")
	var ids: Array = Scenarios.MAPS.keys()
	for i: int in range(0, ids.size(), 2):
		var row: HBoxContainer = _row()
		for id: StringName in ids.slice(i, i + 2):
			_option(row, id, Scenarios.MAPS[id]["title"], scenario_chosen.emit.bind(id))
	_heading("PA par tour (relance le combat)")
	var ap_row: HBoxContainer = _row()
	for ap: int in [regles.ap_default, regles.ap_variant]:
		_option(ap_row, "pa%d" % ap, "%d PA" % ap, ap_chosen.emit.bind(ap))
	_heading("Connaissance des familles")
	var known: HBoxContainer = _row()
	var names: Array[String] = ["0 · inconnu", "1 · type", "2 · complet"]
	for level: int in range(3):
		_option(known, "savoir%d" % level, names[level], knowledge_chosen.emit.bind(level))
	_heading("Son")
	var sound: HBoxContainer = _row()
	_option(sound, "musique", "Musique", _toggle.bind("music_on"))
	_option(sound, "effets", "Effets", _toggle.bind("sfx_on"))
	_option(sound, "muet", "Muet", _toggle.bind("muted"))
	_volume("Musique", "music_volume")
	_volume("Effets", "sfx_volume")
	var motifs: HBoxContainer = _row()
	_option(motifs, "four", "Motif du Four", motif_chosen.emit.bind(&"four"))
	_option(motifs, "marais", "Motif du Marais", motif_chosen.emit.bind(&"marais"))
	_heading("Confort")
	var comfort: HBoxContainer = _row()
	_option(comfort, "calme", "Animations réduites", _toggle.bind("reduced_motion"))
	_option(comfort, "guide", "Revoir le guide", guide_requested.emit)
	_heading("Salles de donjon")
	var rooms: Array[StringName] = [&"four_1", &"four_2", &"marais_1", &"marais_2", &"seuil_1"]
	for i: int in range(0, rooms.size(), 2):
		var room_row: HBoxContainer = _row()
		for id: StringName in rooms.slice(i, i + 2):
			_option(room_row, id, String(id).replace("_", " "), scenario_chosen.emit.bind(id))
	_heading("Jalon D")
	var d_row: HBoxContainer = _row()
	_option(d_row, "talents", "Tout équiper", talents_requested.emit)
	_option(d_row, "budget", "Budget +4", budget_requested.emit)
	var seed_row: HBoxContainer = _row()
	_option(seed_row, "rejeu", "Rejouer placement", replay_requested.emit)
	_option(seed_row, "retirage", "Nouveau placement", reroll_requested.emit)
	var hist_row: HBoxContainer = _row()
	_option(hist_row, "historique", "Départ historique", historical_requested.emit)
	spawn_label = Fonts.label("Placement : cartes d'entraînement fixes.", 13)
	spawn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(spawn_label)
	_heading("Partie")
	var home_row: HBoxContainer = _row()
	_option(home_row, "accueil", "Accueil", home_requested.emit)


func _heading(text: String) -> void:
	_list.add_child(Fonts.label(text, 15, true))


func _row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_list.add_child(row)
	return row


func _option(row: HBoxContainer, key: String, caption: String, action: Callable) -> void:
	var b: InkButton = InkButton.make(caption, InkButton.PLAIN, Vector2(60, 44))
	b.font_size = 15
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	buttons[key] = b
	row.add_child(b)


func _volume(caption: String, property: String) -> void:
	var row: HBoxContainer = _row()
	var name_label: Label = Fonts.label(caption, 14)
	name_label.custom_minimum_size = Vector2(70, 0)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_label)
	var slider: HSlider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = _settings.get(property)
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size = Vector2(0, 40)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var track: StyleBoxFlat = Fonts.box(Palette.PAPER_DARK, Color(Palette.INK, 0.5), 1, 5)
	track.set_content_margin_all(5)
	var filled: StyleBoxFlat = Fonts.box(Palette.WATER, Palette.INK, 1, 5)
	filled.set_content_margin_all(5)
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	slider.value_changed.connect(func(v: float) -> void:
		_settings.set(property, v)
		settings_changed.emit())
	row.add_child(slider)


func _toggle(property: String) -> void:
	_settings.set(property, not bool(_settings.get(property)))
	settings_changed.emit()


func show_spawn(text: String) -> void:
	if spawn_label != null:
		spawn_label.text = text


func arrange(area: Vector2, insets: Vector4) -> void:
	var side: float = maxf(12.0, (area.x - 520.0) * 0.5)
	_margin.add_theme_constant_override("margin_left", int(side + insets.x))
	_margin.add_theme_constant_override("margin_right", int(side + insets.z))
	_margin.add_theme_constant_override("margin_top", int(10.0 + insets.y))
	_margin.add_theme_constant_override("margin_bottom", int(8.0 + insets.w))


func show_state(scenario: StringName, ap: int, level: int, motif: StringName) -> void:
	for key: String in buttons:
		var on: bool = key == String(scenario) or key == "pa%d" % ap or key == "savoir%d" % level or key == String(motif)
		match key:
			"musique":
				on = _settings.music_on
			"effets":
				on = _settings.sfx_on
			"muet":
				on = _settings.muted
			"calme":
				on = _settings.reduced_motion
		buttons[key].update(on, false, false)
