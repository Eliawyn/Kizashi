extends Node
## Sons et motifs synthétisés au démarrage. Deux bus distincts, musique et effets, avec limiteur.

const Settings := preload("res://scripts/game/settings.gd")

const RATE: int = 22050
const PEAK: float = 0.42
const VOICES: int = 4
const BUS_MUSIC: StringName = &"Musique"
const BUS_SFX: StringName = &"Effets"

const PREVIEW: StringName = &"apercu"
const FIRE: StringName = &"feu"
const WATER: StringName = &"eau"
const INTERRUPTED: StringName = &"tir_interrompu"
const IMPACT: StringName = &"impact"
const STEP: StringName = &"pas"
const HEAL: StringName = &"soin"
const VICTORY: StringName = &"victoire"
const DEFEAT: StringName = &"defaite"
const SHIELD: StringName = &"bouclier"
const SEAL: StringName = &"sceau"

## Partition des effets : [fréquence début, fréquence fin, départ, durée, timbre].
const SCORES: Dictionary = {
	PREVIEW: [[740.0, 740.0, 0.0, 0.13, &"sinus"], [988.0, 988.0, 0.1, 0.2, &"sinus"]],
	FIRE: [[210.0, 75.0, 0.0, 0.34, &"percussion"]],
	WATER: [[390.0, 390.0, 0.0, 0.16, &"sinus"], [590.0, 590.0, 0.09, 0.16, &"sinus"],
		[780.0, 780.0, 0.18, 0.28, &"sinus"]],
	INTERRUPTED: [[1050.0, 1050.0, 0.0, 0.12, &"sinus"], [760.0, 760.0, 0.1, 0.24, &"sinus"]],
	IMPACT: [[540.0, 240.0, 0.0, 0.2, &"percussion"]],
	STEP: [[170.0, 120.0, 0.0, 0.07, &"terre"]],
	HEAL: [[523.0, 523.0, 0.0, 0.16, &"sinus"], [659.0, 659.0, 0.09, 0.26, &"sinus"]],
	VICTORY: [[293.7, 293.7, 0.0, 0.3, &"terre"], [440.0, 440.0, 0.16, 0.3, &"terre"],
		[587.3, 587.3, 0.32, 0.6, &"terre"]],
	DEFEAT: [[220.0, 220.0, 0.0, 0.4, &"terre"], [146.8, 146.8, 0.26, 0.8, &"terre"]],
	SHIELD: [[392.0, 392.0, 0.0, 0.14, &"sinus"], [523.0, 523.0, 0.08, 0.22, &"sinus"]],
	SEAL: [[196.0, 98.0, 0.0, 0.28, &"terre"], [147.0, 110.0, 0.12, 0.3, &"terre"]],
}

## Four des échos : ré–la grave sur terre cuite. Temps en secondes, boucle de 8 s.
const KILN: Array = [
	[73.4, 0.0, 1.6], [110.0, 1.0, 1.4], [146.8, 1.5, 0.7], [73.4, 2.0, 1.6], [110.0, 3.0, 1.2],
	[73.4, 4.0, 1.6], [110.0, 5.0, 1.4], [174.6, 5.5, 0.7], [146.8, 6.0, 0.9], [110.0, 7.0, 1.0],
]
## Marais de papier : gouttes et corde pincée. Esquisse d'écoute, sans contenu de jeu.
const MARSH: Array = [
	[587.3, 0.0, 0.9], [880.0, 0.7, 0.7], [1174.7, 1.15, 0.4], [698.5, 2.1, 0.9], [880.0, 2.9, 0.7],
	[587.3, 4.0, 0.9], [1318.5, 4.55, 0.4], [880.0, 5.2, 0.8], [784.0, 6.3, 0.9], [1174.7, 7.05, 0.4],
]

var last_played: StringName = &""
var play_count: int = 0

var _settings: Settings
var _streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _motif: StringName = &"four"
var _next_voice: int = 0


func setup(settings: Settings) -> void:
	_settings = settings
	_ensure_bus(BUS_MUSIC)
	_ensure_bus(BUS_SFX)
	for key: StringName in SCORES:
		_streams[key] = to_wav(render_score(SCORES[key]), false)
	_streams[&"four"] = to_wav(render_motif(KILN, &"terre"), true)
	for i: int in range(VOICES):
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.bus = BUS_SFX
		add_child(voice)
		_voices.append(voice)
	_music = AudioStreamPlayer.new()
	_music.bus = BUS_MUSIC
	add_child(_music)
	apply_settings()


func _exit_tree() -> void:
	for player: AudioStreamPlayer in _voices + [_music]:
		player.stop()
		player.stream = null


func apply_settings() -> void:
	var music_gain: float = _settings.music_volume if music_audible() else 0.0
	var sfx_gain: float = _settings.sfx_volume if sfx_audible() else 0.0
	_set_bus(BUS_MUSIC, music_gain)
	_set_bus(BUS_SFX, sfx_gain)
	if music_audible() and not _music.playing:
		_music.stream = _streams[_motif]
		_music.play()
	elif not music_audible() and _music.playing:
		_music.stop()
	if not sfx_audible():
		for voice: AudioStreamPlayer in _voices:
			voice.stop()


func music_audible() -> bool:
	return _settings.music_on and not _settings.muted and _settings.music_volume > 0.0


func sfx_audible() -> bool:
	return _settings.sfx_on and not _settings.muted and _settings.sfx_volume > 0.0


func set_motif(motif: StringName) -> void:
	_motif = motif
	if not _streams.has(motif):
		_streams[motif] = to_wav(render_motif(MARSH, &"corde"), true)
	_music.stop()
	apply_settings()


## Joue un effet. Renvoie faux si les effets sont coupés.
func play(key: StringName) -> bool:
	if not sfx_audible():
		return false
	var voice: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = _streams[key]
	voice.play()
	last_played = key
	play_count += 1
	return true


func music_playing() -> bool:
	return _music.playing


static func _ensure_bus(name: StringName) -> void:
	if AudioServer.get_bus_index(name) >= 0:
		return
	var index: int = AudioServer.bus_count
	AudioServer.add_bus(index)
	AudioServer.set_bus_name(index, name)
	AudioServer.set_bus_send(index, &"Master")
	var limiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
	limiter.ceiling_db = -3.0
	AudioServer.add_bus_effect(index, limiter)


static func _set_bus(name: StringName, gain: float) -> void:
	var index: int = AudioServer.get_bus_index(name)
	AudioServer.set_bus_mute(index, gain <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(gain, 0.0001)))


# --- Synthèse ------------------------------------------------------------------------------------

static func render_score(score: Array) -> PackedFloat32Array:
	var length: float = 0.0
	for note: Array in score:
		length = maxf(length, float(note[2]) + float(note[3]))
	var mix: PackedFloat32Array = PackedFloat32Array()
	mix.resize(int(length * RATE) + 64)
	for note: Array in score:
		_add_note(mix, note[0], note[1], note[2], note[3], note[4], false)
	return _normalized(mix)


static func render_motif(notes: Array, timbre: StringName) -> PackedFloat32Array:
	var mix: PackedFloat32Array = PackedFloat32Array()
	mix.resize(8 * RATE)
	for note: Array in notes:
		_add_note(mix, note[0], note[0], note[1], note[2], timbre, true)
	return _normalized(mix)


static func _add_note(mix: PackedFloat32Array, from: float, to: float, start: float, length: float,
		timbre: StringName, wraps: bool) -> void:
	var noise: RandomNumberGenerator = RandomNumberGenerator.new()
	noise.seed = 7
	var first: int = int(start * RATE)
	var count: int = int(length * RATE)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / count
		phase += TAU * from * pow(to / from, t) / RATE
		var fade: float = minf(1.0, float(i) / (0.004 * RATE)) * minf(1.0, (count - i) / (0.01 * RATE))
		var sample: float = 0.0
		match timbre:
			&"percussion":
				sample = sin(phase) * exp(-4.0 * t) + noise.randf_range(-0.5, 0.5) * exp(-22.0 * t)
			&"terre":
				# Partiels inharmoniques d'un pot frappé.
				sample = sin(phase) * exp(-4.0 * t) + 0.38 * sin(phase * 2.76) * exp(-9.0 * t) \
						+ 0.16 * sin(phase * 5.4) * exp(-18.0 * t)
			&"corde":
				sample = sin(phase) * exp(-5.0 * t) + 0.45 * sin(phase * 2.0) * exp(-8.0 * t) \
						+ 0.2 * sin(phase * 3.0) * exp(-13.0 * t)
			_:
				sample = sin(phase) * exp(-3.0 * t)
		var at: int = first + i
		if wraps:
			at %= mix.size()
		if at < mix.size():
			mix[at] += sample * fade


static func _normalized(mix: PackedFloat32Array) -> PackedFloat32Array:
	var loudest: float = 0.0001
	for v: float in mix:
		loudest = maxf(loudest, absf(v))
	for i: int in range(mix.size()):
		mix[i] *= PEAK / loudest
	return mix


static func to_wav(samples: PackedFloat32Array, loops: bool) -> AudioStreamWAV:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	if loops and samples.size() > 0:
		# Le mixeur Android peut lire une trame après loop_end. Une copie de la première
		# trame, placée juste après la boucle, garde la lecture dans le tampon.
		bytes.append(bytes[0])
		bytes.append(bytes[1])
	wav.data = bytes
	if loops and samples.size() > 0:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav
