class_name Reward
extends Control
## Reward screen after a won fight, in two quick steps:
##   1. "Victory": two spells to choose from (each with its passive), or
##      Skip to keep the build as it is.
##   2. "Replace which?": the new spell on top, the three equipped spells
##      under it; tap the one to drop (its passive goes with it), or Back.
## Emits `finished` with the build for the next fight.

signal finished(spells: Array[SpellData])

var equipped: Array[SpellData] = []
var offers: Array[SpellData] = []
var _choice: SpellData
var _title := ""
var _busy := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


## Offers two spells of `tier` from `pool` that are not equipped,
## topped up from the tiers below when there are not enough (better
## spells unlock as the run goes on). `title` heads the first step.
func open(pool: Array[SpellData], p_equipped: Array[SpellData], title: String, tier: int) -> void:
	equipped = p_equipped.duplicate()
	_title = title
	offers.clear()
	for level in range(tier, 0, -1):
		var candidates: Array[SpellData] = []
		for spell in pool:
			if spell.tier == level and not equipped.has(spell) and not offers.has(spell):
				candidates.append(spell)
		candidates.shuffle()
		for spell in candidates:
			if offers.size() < 2:
				offers.append(spell)
	_choice = null
	_build()
	show()


func _clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _build() -> void:
	_clear()
	var rows := SpellCards.screen(self)
	if _choice == null:
		_header(rows, _title, "Take one spell. Its passive comes with it.")
		var hand := _hand(rows)
		for spell in offers:
			var card := SpellCards.tall(spell)
			card.gui_input.connect(_on_offer_input.bind(spell, card))
			hand.add_child(card)
		_filler(rows)
		var skip := SpellCards.flat_button("Skip")
		skip.pressed.connect(_finish)
		rows.add_child(skip)
		return
	_header(rows, "Replace which?", "")
	var top := _hand(rows)
	var spacer_l := Control.new()
	spacer_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer_l)
	top.add_child(SpellCards.tall(_choice, "New"))
	var spacer_r := Control.new()
	spacer_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer_r)
	var arrow := SpellCards.label("Tap the spell to let go.", 32, SpellCards.TEXT_DIM)
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(arrow)
	var hand := _hand(rows)
	for spell in equipped:
		var card := SpellCards.tall(spell)
		card.gui_input.connect(_on_replace_input.bind(spell, card))
		hand.add_child(card)
	_filler(rows)
	var back := SpellCards.flat_button("Back")
	back.pressed.connect(_back)
	rows.add_child(back)


func _header(rows: VBoxContainer, title: String, subtitle: String) -> void:
	var head := SpellCards.title(title, 72, SpellCards.TEXT)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(head)
	if subtitle != "":
		var sub := SpellCards.label(subtitle, 38, SpellCards.TEXT_DIM)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(sub)


## A row of cards, side by side.
func _hand(rows: VBoxContainer) -> HBoxContainer:
	var hand := HBoxContainer.new()
	hand.add_theme_constant_override("separation", 48)
	hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(hand)
	return hand


func _filler(rows: VBoxContainer) -> void:
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(filler)


## Brief highlight so the tap is felt. False when the event is not a tap.
func _tapped(event: InputEvent, card: Control) -> bool:
	if _busy or not SpellCards.is_tap(event):
		return false
	_busy = true
	var lift := card.create_tween()
	lift.tween_property(card, "position:y", card.position.y - 24.0, 0.1)
	await get_tree().create_timer(0.12).timeout
	_busy = false
	return true


func _on_offer_input(event: InputEvent, spell: SpellData, card: Control) -> void:
	if await _tapped(event, card):
		_choice = spell
		_build()


func _on_replace_input(event: InputEvent, old: SpellData, card: Control) -> void:
	if await _tapped(event, card):
		equipped[equipped.find(old)] = _choice
		_finish()


func _back() -> void:
	_choice = null
	_build()


func _finish() -> void:
	finished.emit(equipped.duplicate())
