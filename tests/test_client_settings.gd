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
