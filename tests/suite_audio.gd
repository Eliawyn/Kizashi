extends "res://tests/suite_base.gd"

const Synth := preload("res://scripts/audio/synth.gd")


## Fréquence moyenne sur une fenêtre, par comptage des passages à zéro.
func _pitch(samples: PackedFloat32Array, from: float, to: float) -> float:
	var crossings: int = 0
	for i: int in range(int(from * Synth.RATE) + 1, int(to * Synth.RATE)):
		if signf(samples[i]) != signf(samples[i - 1]):
			crossings += 1
	return crossings / 2.0 / (to - from)


func _near(actual: float, expected: float, message: String) -> void:
	check(absf(actual - expected) < expected * 0.05, "%s : %.0f Hz au lieu de %.0f" % [message, actual, expected])


func _synth(settings: Settings) -> Synth:
	var synth: Synth = Synth.new()
	tree.root.add_child(synth)
	synth.setup(settings)
	return synth


func test_hauteurs_demandees() -> void:
	var preview: PackedFloat32Array = Synth.render_score(Synth.SCORES[Synth.PREVIEW])
	_near(_pitch(preview, 0.02, 0.09), 740.0, "aperçu, première note")
	_near(_pitch(preview, 0.16, 0.28), 988.0, "aperçu, seconde note")
	var interrupted: PackedFloat32Array = Synth.render_score(Synth.SCORES[Synth.INTERRUPTED])
	_near(_pitch(interrupted, 0.02, 0.09), 1050.0, "tir interrompu, première note")
	_near(_pitch(interrupted, 0.14, 0.32), 760.0, "tir interrompu, seconde note")
	var water: PackedFloat32Array = Synth.render_score(Synth.SCORES[Synth.WATER])
	_near(_pitch(water, 0.01, 0.08), 390.0, "eau, première note")
	_near(_pitch(water, 0.36, 0.44), 780.0, "eau, dernière note")
	equal(Synth.SCORES[Synth.WATER][1][0], 590.0, "eau, deuxième note")
	equal([Synth.SCORES[Synth.FIRE][0][0], Synth.SCORES[Synth.FIRE][0][1]], [210.0, 75.0], "feu descendant")


func test_gain_limite() -> void:
	for key: StringName in Synth.SCORES:
		var loudest: float = 0.0
		for v: float in Synth.render_score(Synth.SCORES[key]):
			loudest = maxf(loudest, absf(v))
		check(loudest <= Synth.PEAK + 0.001 and loudest > 0.2, "crête de %s : %.2f" % [key, loudest])


func test_mode_muet_et_bus_separes() -> void:
	var settings: Settings = Settings.new(fresh_folder("audio"))
	var synth: Synth = _synth(settings)
	check(synth.play(Synth.PREVIEW), "effet joué")
	check(synth.music_playing(), "musique jouée")
	settings.sfx_on = false
	synth.apply_settings()
	check(not synth.play(Synth.PREVIEW) and synth.music_playing(), "effets coupés, musique intacte")
	settings.sfx_on = true
	settings.music_on = false
	synth.apply_settings()
	check(synth.play(Synth.PREVIEW) and not synth.music_playing(), "musique coupée, effets intacts")
	settings.music_on = true
	settings.muted = true
	synth.apply_settings()
	check(not synth.play(Synth.PREVIEW) and not synth.music_playing(), "mode muet")
	for bus: StringName in [Synth.BUS_MUSIC, Synth.BUS_SFX]:
		check(AudioServer.is_bus_mute(AudioServer.get_bus_index(bus)), "bus %s muet" % bus)
	synth.queue_free()
	await tree.process_frame


func test_superpositions_bornees() -> void:
	var synth: Synth = _synth(Settings.new(fresh_folder("audio")))
	for i: int in range(20):
		synth.play(Synth.IMPACT)
	var players: int = 0
	for child: Node in synth.get_children():
		if child is AudioStreamPlayer:
			players += 1
	equal(players, Synth.VOICES + 1, "voix d'effets et une voix de musique")
	synth.queue_free()
	await tree.process_frame


func test_boucle_musique_reste_dans_le_tampon() -> void:
	var samples: PackedFloat32Array = PackedFloat32Array([0.25, -0.5, 0.1])
	var wav: AudioStreamWAV = Synth.to_wav(samples, true)
	equal(wav.loop_end, 3, "la boucle garde sa durée")
	equal(wav.data.size(), 8, "une trame suit la boucle")
	equal(wav.data[6], wav.data[0], "cette trame reprend le début, octet bas")
	equal(wav.data[7], wav.data[1], "cette trame reprend le début, octet haut")
	equal(Synth.to_wav(samples, false).data.size(), 6, "un effet n'est pas prolongé")
