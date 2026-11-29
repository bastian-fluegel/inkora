extends TestCase
## Klanglandschaft (ADR-014): Tageszeit-Überblendung und nahtlose Schleifen.


func test_time_weights_follow_the_sun() -> void:
	check(SoundScape.time_weight("always", -1.0) == 1.0, "always klingt immer")
	check(SoundScape.time_weight("day", 0.8) == 1.0 and SoundScape.time_weight("night", 0.8) == 0.0, "mittags nur Tag")
	check(SoundScape.time_weight("night", -0.5) == 1.0 and SoundScape.time_weight("day", -0.5) == 0.0, "nachts nur Nacht")
	var dusk_day: float = SoundScape.time_weight("day", 0.02)
	var dusk_night: float = SoundScape.time_weight("night", 0.02)
	check(dusk_day > 0.0 and dusk_night > 0.0 and is_equal_approx(dusk_day + dusk_night, 1.0), "in der Dämmerung überblendet")


func test_ambient_sounds_loop_without_changing_the_file() -> void:
	var original: AudioStreamWAV = load("res://packs/inkora/sounds/wind.wav")
	var looped: AudioStream = SoundScape.looping(original)
	check(looped is AudioStreamWAV and (looped as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "Wind läuft im Kreis")
	var frames: int = (looped as AudioStreamWAV).loop_end
	check(absi(frames - 16 * 22050) <= 2, "Schleife über die ganze Datei (%d Proben)" % frames)
	check(original.loop_mode == AudioStreamWAV.LOOP_DISABLED, "die geladene Datei selbst bleibt unverändert")
