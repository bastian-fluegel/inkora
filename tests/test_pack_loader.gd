extends TestCase
## Pack-Loader: lädt gültige Packs, lehnt kaputte mit klarer Meldung ab.
## Test-Packs liegen in tests/fixtures/packs/.

const FIXTURES: String = "res://tests/fixtures/packs/"


func _load() -> Array:
	var registry := Registry.new()
	var report: PackLoader.Report = PackLoader.load_packs(FIXTURES, registry)
	return [registry, report]


func _error_for(report: PackLoader.Report, pack_id: String) -> String:
	for error: String in report.errors:
		if error.begins_with("Pack „%s“" % pack_id):
			return error
	return ""


func test_valid_packs_load_in_dependency_order() -> void:
	var report: PackLoader.Report = _load()[1]
	check(report.loaded == PackedStringArray(["base", "extra"]),
		"genau base und extra geladen, base zuerst (war %s)" % [report.loaded])


func test_needs_from_packs_are_registered() -> void:
	var registry: Registry = _load()[0]
	check(registry.ids(InkoraApi.CATEGORY_NEEDS) == PackedStringArray(["base:thirst", "extra:warmth"]),
		"Bedürfnisse beider gültiger Packs sind da")
	var thirst: Dictionary = registry.get_entry(InkoraApi.CATEGORY_NEEDS, "base:thirst")
	check(thirst.get("name") == "Durst gestillt", "Name übernommen")
	check(is_equal_approx(thirst.get("decay_per_hour", 0.0), 10.0), "Abnahme übernommen")
	check(thirst.is_read_only(), "Definition ist schreibgeschützt")


func test_wrong_api_version_is_rejected_clearly() -> void:
	var error: String = _error_for(_load()[1], "old_api")
	check(error.contains("99") and error.contains(str(InkoraApi.VERSION)),
		"Meldung nennt beide Versionen (war: %s)" % error)


func test_foreign_namespace_is_rejected() -> void:
	var setup: Array = _load()
	check(not _error_for(setup[1], "wrong_namespace").is_empty(), "Pack abgelehnt")
	check(not (setup[0] as Registry).has_entry(InkoraApi.CATEGORY_NEEDS, "base:stolen"),
		"fremde ID nicht eingetragen")


func test_pack_is_all_or_nothing() -> void:
	var setup: Array = _load()
	check(_error_for(setup[1], "broken").contains("start"), "Fehler nennt das Feld")
	check(not (setup[0] as Registry).has_entry(InkoraApi.CATEGORY_NEEDS, "broken:ok"),
		"auch der gültige Eintrag des kaputten Packs fehlt")


func test_missing_or_rejected_dependency_rejects_pack() -> void:
	var report: PackLoader.Report = _load()[1]
	check(_error_for(report, "lonely").contains("nowhere"), "fehlende Abhängigkeit genannt")
	check(_error_for(report, "child").contains("broken"), "abgelehnte Abhängigkeit genannt")


func test_manifest_problems_are_rejected() -> void:
	var report: PackLoader.Report = _load()[1]
	check(not _error_for(report, "wrong_folder").is_empty(), "ID ≠ Ordnername abgelehnt")
	check(not _error_for(report, "bad_json").is_empty(), "kaputtes JSON abgelehnt")


func test_unknown_category_is_only_a_note() -> void:
	var report: PackLoader.Report = _load()[1]
	var noted: bool = false
	for note: String in report.notes:
		noted = noted or (note.contains("base") and note.contains("plants"))
	check(noted, "unbekannte Kategorie als Hinweis vermerkt")
	check(_error_for(report, "base").is_empty(), "base deswegen nicht abgelehnt")


func test_real_base_game_loads_without_errors() -> void:
	var registry := Registry.new()
	var report: PackLoader.Report = PackLoader.load_packs("res://packs/", registry)
	check(report.errors.is_empty(), "keine Fehler im Basisspiel: %s" % [report.errors])
	check(report.loaded.has("inkora"), "inkora geladen")
	check(registry.has_entry(InkoraApi.CATEGORY_NEEDS, "inkora:satiety"), "Sättigung kommt aus dem Pack")
