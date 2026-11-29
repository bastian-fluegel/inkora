extends TestCase
## Einstellungen speichern, laden und gegen kaputte Werte absichern.

const PATH: String = "user://test_settings.cfg"


func _clean() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_defaults_without_file() -> void:
	_clean()
	var settings := ClientSettings.new(PATH)
	settings.load_from_disk()
	check(settings.watercolor_strength == 1.0, "ohne Datei: voller Stil")


func test_save_and_load_round_trip() -> void:
	_clean()
	var settings := ClientSettings.new(PATH)
	settings.set_watercolor_strength(0.35)
	check(settings.save_to_disk() == OK, "speichern klappt")
	var again := ClientSettings.new(PATH)
	again.load_from_disk()
	check(is_equal_approx(again.watercolor_strength, 0.35), "Wert kommt zurück (war %.2f)" % again.watercolor_strength)
	_clean()


func test_volume_round_trip_and_clamp() -> void:
	_clean()
	var settings := ClientSettings.new(PATH)
	settings.load_from_disk()
	check(is_equal_approx(settings.volume, 0.8), "ohne Datei: 80 % Lautstärke")
	settings.set_volume(0.25)
	settings.save_to_disk()
	var again := ClientSettings.new(PATH)
	again.load_from_disk()
	check(is_equal_approx(again.volume, 0.25), "Lautstärke überlebt Speichern und Laden")
	again.set_volume(7.0)
	check(again.volume == 1.0, "Lautstärke auf 1 begrenzt")
	again.set_volume(0.0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")), "bei 0 ist alles still")
	again.set_volume(0.8)
	_clean()


func test_values_are_clamped() -> void:
	var settings := ClientSettings.new(PATH)
	settings.set_watercolor_strength(3.0)
	check(settings.watercolor_strength == 1.0, "über 1 wird 1")
	settings.set_watercolor_strength(-2.0)
	check(settings.watercolor_strength == 0.0, "unter 0 wird 0")
	settings.set_watercolor_strength(1.0)


func test_broken_file_values_fall_back() -> void:
	_clean()
	var file := ConfigFile.new()
	file.set_value(ClientSettings.SECTION_STYLE, ClientSettings.KEY_WATERCOLOR, "viel")
	file.save(PATH)
	var settings := ClientSettings.new(PATH)
	settings.load_from_disk()
	check(settings.watercolor_strength == 1.0, "Text statt Zahl: Standard bleibt")
	file.set_value(ClientSettings.SECTION_STYLE, ClientSettings.KEY_WATERCOLOR, 7.5)
	file.save(PATH)
	settings.load_from_disk()
	check(settings.watercolor_strength == 1.0, "zu groß: auf 1 begrenzt")
	_clean()
