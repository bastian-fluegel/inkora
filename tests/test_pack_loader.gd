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
		noted = noted or (note.contains("base") and note.contains("recipes"))
	check(noted, "unbekannte Kategorie als Hinweis vermerkt")
	check(_error_for(report, "base").is_empty(), "base deswegen nicht abgelehnt")


func test_real_base_game_loads_without_errors() -> void:
	var registry := Registry.new()
	var report: PackLoader.Report = PackLoader.load_packs("res://packs/", registry)
	check(report.errors.is_empty(), "keine Fehler im Basisspiel: %s" % [report.errors])
	check(report.loaded.has("inkora"), "inkora geladen")
	check(registry.has_entry(InkoraApi.CATEGORY_NEEDS, "inkora:satiety"), "Sättigung kommt aus dem Pack")


func test_items_and_placements_are_registered() -> void:
	var registry: Registry = _load()[0]
	check(registry.ids(InkoraApi.CATEGORY_ITEMS) == PackedStringArray(["base:berry", "base:stone", "extra:tea"]),
		"Gegenstände der gültigen Packs sind da")
	var berry: Dictionary = registry.get_entry(InkoraApi.CATEGORY_ITEMS, "base:berry")
	check(berry.get("satisfies") == {"base:thirst": 15.0}, "satisfies übernommen")
	check(berry.get("visual") == FIXTURES + "base/visuals/thing.tscn", "Grafikpfad im Pack aufgelöst")
	check(registry.ids(InkoraApi.CATEGORY_WORLD_ITEMS).size() == 3, "drei Platzierungen aus base")


func test_items_may_use_needs_of_dependencies() -> void:
	var registry: Registry = _load()[0]
	var tea: Dictionary = registry.get_entry(InkoraApi.CATEGORY_ITEMS, "extra:tea")
	check(tea.get("satisfies", {}).has("base:thirst"), "extra nutzt das Bedürfnis aus base")


func test_item_problems_are_rejected() -> void:
	var report: PackLoader.Report = _load()[1]
	check(_error_for(report, "bad_item_need").contains("nowhere:hunger"), "unbekanntes Bedürfnis genannt")
	check(_error_for(report, "bad_item_visual").contains("eigenen Pack"), "Grafik außerhalb des Packs abgelehnt")
	check(_error_for(report, "missing_visual").contains("nicht gefunden"), "fehlende Grafik abgelehnt")


func test_placement_problems_are_rejected() -> void:
	var report: PackLoader.Report = _load()[1]
	check(_error_for(report, "bad_placement").contains("bad_placement:ghost"), "unbekannter Gegenstand genannt")
	check(not _error_for(report, "far_placement").is_empty(), "Platzierung außerhalb des Tals abgelehnt")


func test_unknown_fields_are_noted() -> void:
	var report: PackLoader.Report = _load()[1]
	var noted: bool = false
	for note: String in report.notes:
		noted = noted or (note.contains("color") and note.contains("base:berry"))
	check(noted, "unbekanntes Feld als Hinweis vermerkt")


func test_real_apple_comes_from_the_pack() -> void:
	var registry := Registry.new()
	var report: PackLoader.Report = PackLoader.load_packs("res://packs/", registry)
	check(report.errors.is_empty(), "keine Fehler: %s" % [report.errors])
	var apple: Dictionary = registry.get_entry(InkoraApi.CATEGORY_ITEMS, "inkora:apple")
	check(apple.get("satisfies") == {"inkora:satiety": 20.0}, "Apfel füllt die Sättigung um 20")
	check(ResourceLoader.exists(apple.get("visual", "")), "Apfel-Grafik existiert")
	check(registry.ids(InkoraApi.CATEGORY_WORLD_ITEMS).size() >= 1, "mindestens ein Apfel liegt im Tal")


func test_find_text_and_place_are_loaded_and_checked() -> void:
	var setup: Array = _load()
	var registry: Registry = setup[0]
	check(registry.get_entry(InkoraApi.CATEGORY_ITEMS, "base:stone").get("journal_on_find") == "Ein glatter Stein.",
		"Fundtext auch an nicht Essbarem erlaubt")
	check(registry.get_entry(InkoraApi.CATEGORY_WORLD_ITEMS, "base:berry_here").get("place") == "direkt vor dir",
		"Ortsname übernommen")
	check(_error_for(setup[1], "bad_place").contains("60"), "zu langer Ortsname abgelehnt")


func test_journal_text_is_loaded_and_checked() -> void:
	var setup: Array = _load()
	var berry: Dictionary = (setup[0] as Registry).get_entry(InkoraApi.CATEGORY_ITEMS, "base:berry")
	check(berry.get("journal_on_eat") == "Eine Beere, sauer.", "Tagebuchtext übernommen")
	check(_error_for(setup[1], "bad_journal").contains("nicht essbar"),
		"Tagebuchtext an nicht Essbarem abgelehnt")


func test_drift_radius_is_loaded_and_checked() -> void:
	var setup: Array = _load()
	var registry: Registry = setup[0]
	check(registry.get_entry(InkoraApi.CATEGORY_WORLD_ITEMS, "base:berry_far").get("drift_radius") == 5.0,
		"drift_radius übernommen")
	check(not registry.get_entry(InkoraApi.CATEGORY_WORLD_ITEMS, "base:berry_here").has("drift_radius"),
		"ohne Angabe kein Radius")
	check(_error_for(setup[1], "bad_drift").contains("drift_radius"), "zu großer Radius abgelehnt")


func test_plants_and_scatter_rules_are_loaded_and_checked() -> void:
	var setup: Array = _load()
	var registry: Registry = setup[0]
	var shrub: Dictionary = registry.get_entry(InkoraApi.CATEGORY_PLANTS, "base:shrub")
	check(shrub.get("collision_radius") == 0.3 and String(shrub.get("visual")).ends_with("thing.tscn"), "Pflanze übernommen")
	check(registry.get_entry(InkoraApi.CATEGORY_PLANTS, "base:grass").get("collision_radius") == 0.0, "ohne Radius: begehbar")
	var rule: Dictionary = registry.get_entry(InkoraApi.CATEGORY_SCATTER, "base:shrubs")
	check(rule.get("count") == 12 and rule.get("spacing") == 4.0, "Regel übernommen")
	check(rule.get("scale_min") == 0.85 and rule.get("slope_min") == 0.0, "fehlende Felder bekommen Standardwerte")
	check(_error_for(setup[1], "bad_plant").contains("collision_radius"), "zu großer Stamm abgelehnt")
	check(_error_for(setup[1], "bad_scatter").contains("bad_scatter:ghost"), "Regel mit unbekannter Pflanze abgelehnt")


func test_real_plants_come_from_the_pack() -> void:
	var registry := Registry.new()
	var report: PackLoader.Report = PackLoader.load_packs("res://packs/", registry)
	check(report.errors.is_empty(), "keine Fehler: %s" % [report.errors])
	check(registry.has_entry(InkoraApi.CATEGORY_PLANTS, "inkora:birch"), "Birke aus dem Pack")
	check(registry.ids(InkoraApi.CATEGORY_SCATTER).size() >= 1, "mindestens eine Streuregel")


func test_water_is_loaded_and_checked() -> void:
	var setup: Array = _load()
	var registry: Registry = setup[0]
	var drink: Dictionary = registry.get_entry(InkoraApi.CATEGORY_WATER, "base:drink")
	check(drink.get("name") == "Schöpfen" and is_equal_approx(drink["satisfies"]["base:thirst"], 20.0), "Wasser übernommen")
	check(drink.get("place") == "am Wasser" and drink.get("journal_on_use") == "Kühl.", "Ort und Tagebuchtext übernommen")
	check(_error_for(setup[1], "bad_water").contains("unbekannt"), "unbekanntes Bedürfnis abgelehnt")


func test_real_water_comes_from_the_pack() -> void:
	var registry := Registry.new()
	PackLoader.load_packs("res://packs/", registry)
	var drink: Dictionary = registry.get_entry(InkoraApi.CATEGORY_WATER, "inkora:drink")
	check(drink.get("satisfies", {}).has("inkora:thirst"), "Trinken stillt den Durst aus dem Pack")


func test_sounds_are_loaded_and_checked() -> void:
	var setup: Array = _load()
	var registry: Registry = setup[0]
	var breeze: Dictionary = registry.get_entry(InkoraApi.CATEGORY_SOUNDS, "base:breeze")
	check(breeze.get("role") == "ambient" and breeze.get("time") == "night", "Rolle und Tageszeit übernommen")
	check(String(breeze.get("file", "")).ends_with("base/sounds/tick.wav"), "Pfad im Pack aufgelöst")
	check(is_equal_approx(breeze.get("volume_db", 0.0), -12.0), "Lautstärke übernommen")
	var step: Dictionary = registry.get_entry(InkoraApi.CATEGORY_SOUNDS, "base:step")
	check(step.get("time") == "always" and step.get("volume_db") == 0.0, "Standardwerte für Schritte")
	check(_error_for(setup[1], "bad_sound").contains("role"), "unbekannte Rolle abgelehnt")
	var fox: Dictionary = registry.get_entry(InkoraApi.CATEGORY_ANIMALS, "base:fox")
	check((fox.get("call", []) as PackedStringArray).size() == 1 and is_equal_approx(fox.get("call_every", 0.0), 5.0),
		"Tierruf übernommen")


func test_real_sounds_come_from_the_pack() -> void:
	var registry := Registry.new()
	var report: PackLoader.Report = PackLoader.load_packs("res://packs/", registry)
	check(report.errors.is_empty(), "Basisspiel lädt ohne Fehler (%s)" % ", ".join(report.errors))
	var roles: Dictionary = {}
	for id: String in registry.ids(InkoraApi.CATEGORY_SOUNDS):
		roles[registry.get_entry(InkoraApi.CATEGORY_SOUNDS, id)["role"]] = true
	check(roles.size() == InkoraApi.SOUND_ROLES.size(), "für jede Rolle ein Klang aus dem Pack")
	var bird: Dictionary = registry.get_entry(InkoraApi.CATEGORY_ANIMALS, "inkora:bird")
	check((bird.get("call", []) as PackedStringArray).size() == 3, "Vögel haben drei Rufe")


func test_animals_are_loaded_and_checked() -> void:
	var setup: Array = _load()
	var registry: Registry = setup[0]
	var fox: Dictionary = registry.get_entry(InkoraApi.CATEGORY_ANIMALS, "base:fox")
	check(fox.get("movement") == "ground" and fox.get("count") == 3, "Tier übernommen")
	check(is_equal_approx(fox.get("flee_speed", 0.0), 2.4), "Fluchttempo ohne Angabe: doppeltes Tempo")
	check(registry.get_entry(InkoraApi.CATEGORY_ANIMALS, "base:moth").get("active") == "night", "Aktivzeit übernommen")
	check(_error_for(setup[1], "bad_animal").contains("movement"), "unbekannte Bewegungsart abgelehnt")
