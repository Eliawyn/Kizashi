class_name Loadout
extends Control
## Spell picker for the starting build of a run, as three quick screens:
## one single target spell, one area spell, one mobility spell. Tap a
## spell to take it and go to the next screen. The picks fill the slots in
## that order. Rewards change the build after each fight.

signal confirmed(spells: Array[SpellData])

const STEPS := [
	{"role": SpellData.Role.ATTACK, "title": "Single target"},
	{"role": SpellData.Role.AREA, "title": "Area"},
	{"role": SpellData.Role.PLACEMENT, "title": "Mobility"},
]

var pool: Array[SpellData] = []
var picked: Array[SpellData] = []
var step := 0

var _busy := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


## Starts at the first screen. `previous` (last fight's spells) are
## outlined so the same build is one tap per screen.
func open(p_pool: Array[SpellData], previous: Array[SpellData]) -> void:
	pool = p_pool
	picked = previous.duplicate()
	step = 0
	_build()
	show()


func _build() -> void:
	# Remove now, free later: the Back button rebuilding the screen is
	# still inside its own `pressed` signal.
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var rows := SpellCards.screen(self)

	var info: Dictionary = STEPS[step]
	var count := SpellCards.label("%d / %d" % [step + 1, STEPS.size()], 36, SpellCards.TEXT_DIM)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(count)
	var title := SpellCards.label(info["title"], 76, SpellCards.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	rows.add_child(spacer)

	var previous: SpellData = picked[step] if step < picked.size() else null
	for spell in pool:
		if spell.role == info["role"]:
			var card := SpellCards.make(spell, spell == previous)
			card.gui_input.connect(_on_card_input.bind(spell, card))
			rows.add_child(card)

	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(filler)
	if step > 0:
		var back_button := SpellCards.flat_button("Back")
		back_button.pressed.connect(_go_back)
		rows.add_child(back_button)


func _on_card_input(event: InputEvent, spell: SpellData, card: PanelContainer) -> void:
	if _busy or not SpellCards.is_tap(event):
		return
	_busy = true
	# Brief highlight so the tap is felt, then the next screen.
	card.modulate = Color(1.25, 1.25, 1.25)
	await get_tree().create_timer(0.12).timeout
	_busy = false
	while picked.size() <= step:
		picked.append(null)
	picked[step] = spell
	if step + 1 < STEPS.size():
		step += 1
		_build()
		return
	var chosen: Array[SpellData] = []
	for i in STEPS.size():
		chosen.append(picked[i])
	confirmed.emit(chosen)


func _go_back() -> void:
	step = maxi(0, step - 1)
	_build()
