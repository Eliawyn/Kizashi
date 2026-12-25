extends RefCounted
## Réglages mémorisés, séparés de la sauvegarde du combat.

const FILE_NAME: String = "reglages.cfg"
const SECTION: String = "jeu"

var path: String
var music_on: bool = true
var sfx_on: bool = true
var muted: bool = false
var music_volume: float = 0.6
var sfx_volume: float = 0.8
var reduced_motion: bool = false


func _init(folder: String = "user://") -> void:
	path = folder.path_join(FILE_NAME)
	var file: ConfigFile = ConfigFile.new()
	if file.load(path) != OK:
		return
	music_on = bool(file.get_value(SECTION, "musique", music_on))
	sfx_on = bool(file.get_value(SECTION, "effets", sfx_on))
	muted = bool(file.get_value(SECTION, "muet", muted))
	music_volume = clampf(float(file.get_value(SECTION, "volume_musique", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(file.get_value(SECTION, "volume_effets", sfx_volume)), 0.0, 1.0)
	reduced_motion = bool(file.get_value(SECTION, "animations_reduites", reduced_motion))


func save() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value(SECTION, "musique", music_on)
	file.set_value(SECTION, "effets", sfx_on)
	file.set_value(SECTION, "muet", muted)
	file.set_value(SECTION, "volume_musique", music_volume)
	file.set_value(SECTION, "volume_effets", sfx_volume)
	file.set_value(SECTION, "animations_reduites", reduced_motion)
	file.save(path)
