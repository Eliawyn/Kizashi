extends RefCounted
## Couleurs partagées par le plateau et le HUD.

const PAPER: Color = Color("f6efdb")
const PAPER_DARK: Color = Color("e6d8b8")
const INK: Color = Color("172e32")
const INK_SOFT: Color = Color("172e3299")
const RED: Color = Color("af3b20")
const RED_DEEP: Color = Color("7d2415")
const WATER: Color = Color("106864")
const WATER_LIGHT: Color = Color("8fd0c0")
const OCHRE: Color = Color("e0aa5c")
const GOLD: Color = Color("ffc65a")
const HEAL: Color = Color("7a5a12")
const NEUTRAL: Color = Color("46585b")


static func tone(name: StringName) -> Color:
	match name:
		&"menace":
			return RED
		&"deplacement":
			return WATER
		&"soin":
			return HEAL
	return NEUTRAL
