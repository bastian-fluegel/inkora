extends TestCase
## Speichern und Laden (ADR-010).

const DIR: String = "user://test_saves/"
const PATH: String = DIR + "test.json"
const DELTA: float = 1.0 / 60.0

var _snapshots: Array[Dictionary] = []


func _record(snapshot: Dictionary) -> void:
	_snapshots.append(snapshot)


func _clean() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + file)


func _files() -> PackedStringArray:
	return DirAccess.get_files_at(DIR) if DirAccess.dir_exists_absolute(DIR) else PackedStringArray()


func _server(seed_value: int = 1) -> Array:
	var server := LocalServer.new()
	server.packs_root = "res://tests/fixtures/server_packs/"
	server.save_path = PATH
	server.world_seed = seed_value
	var connection := LocalConnection.new(server)
	var welcome: Dictionary = connection.join()
	connection.snapshot_received.connect(_record)
	return [server, connection, welcome]


func _write_raw(text: String) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_atomic_write_and_read() -> void:
	_clean()
	check(SaveGame.write_atomic(PATH, {"format_version": 1, "x": [1, 2, 3]}) == OK, "erstes Schreiben")
	check(SaveGame.write_atomic(PATH, {"format_version": 1, "x": [4, 5, 6]}) == OK, "Überschreiben")
	var result: Dictionary = SaveGame.read(PATH)
	check(result["status"] == "ok" and result["data"]["x"] == [4.0, 5.0, 6.0], "neuer Stand gelesen (JSON liefert Kommazahlen)")
	check(_files() == PackedStringArray(["test.json"]), "keine .tmp- oder .bak-Reste (waren %s)" % [_files()])
	_clean()


func test_missing_broken_and_too_new_files() -> void:
	_clean()
	check(SaveGame.read(PATH)["status"] == "missing", "keine Datei: missing")
	_write_raw("{ kaputt")
	check(SaveGame.read(PATH)["status"] == "broken", "kein JSON: broken")
	_write_raw("{\"format_version\": 99}")
	var too_new: Dictionary = SaveGame.read(PATH)
	check(too_new["status"] == "too_new" and too_new["message"].contains("99"), "zu neu: Meldung nennt das Format")
	_clean()


func test_vector_conversion_rejects_nonsense() -> void:
	check(SaveGame.list_to_vec3([1, 2.5, 3]) == Vector3(1, 2.5, 3), "Liste wird Vektor")
	check(SaveGame.list_to_vec3(["a", 2, 3], Vector3.ONE) == Vector3.ONE, "Text: Ersatzwert")
	check(SaveGame.list_to_vec3([1, 2], Vector3.ONE) == Vector3.ONE, "zu kurz: Ersatzwert")


func test_round_trip_keeps_world_and_player() -> void:
	_clean()
	var first: Array = _server(7)
	var server: LocalServer = first[0]
	var connection: LocalConnection = first[1]
	server.tick(DELTA)
	connection.send_input({"note_offer": int(_snapshots[-1]["note_offer"]["id"])})  # Fund notieren
	server.tick(DELTA)
	connection.send_input({"interact_target": "base:berry_here"})  # Beere essen
	server.tick(DELTA)
	connection.send_input({"move": Vector2(1, 0), "yaw": 0.8})
	for i: int in range(30):
		server.tick(DELTA)
	for i: int in range(6):
		server.tick(DriftSystem.DRIFT_INTERVAL_HOURS * WorldClock.SECONDS_PER_GAME_HOUR)
	check(server.save_game() == OK, "speichern klappt")
	var before: PlayerState = server.get_player_state(1)
	var hours_before: float = server.game_hours()
	var far_before: Vector3 = _snapshots[-1]["world_items"].filter(
		func(p: Dictionary) -> bool: return p["id"] == "base:berry_far")[0]["position"]
	server.free()

	_snapshots.clear()
	var second: Array = _server(1)  # Seed 1 angefragt, der Spielstand sagt 7
	var loaded: LocalServer = second[0]
	var welcome: Dictionary = second[2]
	var after: PlayerState = loaded.get_player_state(1)
	check(welcome["world_seed"] == 7, "Seed kommt aus dem Spielstand")
	check(welcome["notice"] == "", "keine Meldung bei gutem Stand")
	check(is_equal_approx(loaded.game_hours(), hours_before), "Spielzeit stimmt")
	check(Vector2(after.position.x, after.position.z).distance_to(Vector2(before.position.x, before.position.z)) < 0.01,
		"Position stimmt")
	check(is_equal_approx(welcome["yaw"], before.yaw), "Blickrichtung kommt zum Client")
	check(is_equal_approx(after.needs["base:thirst"], before.needs["base:thirst"]), "Bedürfnis stimmt")
	check(after.journal.size() == 1 and after.journal[0]["text"] == before.journal[0]["text"], "Tagebuch stimmt")
	check(is_equal_approx(after.journal[0]["ink"], before.journal[0]["ink"]), "Tinte stimmt")
	check(after.journal[0]["position"] is Vector3, "Eintragsort ist wieder ein Vektor")
	check(after.offered_moments.has("find|base:berry_here"), "angebotene Momente bleiben angeboten")
	var ids: Array = (welcome["snapshot"]["world_items"] as Array).map(func(p: Dictionary) -> String: return p["id"])
	check(not ids.has("base:berry_here"), "gegessene Beere bleibt weg")
	var far_after: Vector3 = welcome["snapshot"]["world_items"].filter(
		func(p: Dictionary) -> bool: return p["id"] == "base:berry_far")[0]["position"]
	check(far_after.distance_to(far_before) < 0.01, "gewanderte Beere liegt am gewanderten Ort")
	loaded.free()
	_clean()


func test_broken_save_is_set_aside_with_notice() -> void:
	_clean()
	_write_raw("{ kaputt")
	var setup: Array = _server()
	var welcome: Dictionary = setup[2]
	check(String(welcome["notice"]).contains("beschädigt"), "Meldung an den Client (war: %s)" % welcome["notice"])
	var files: PackedStringArray = _files()
	check(files.size() == 1 and files[0].begins_with("test.json.broken-"), "kaputte Datei beiseitegelegt, nicht gelöscht")
	(setup[0] as LocalServer).free()
	_clean()


func test_too_new_save_is_never_overwritten() -> void:
	_clean()
	_write_raw("{\"format_version\": 99}")
	var setup: Array = _server()
	var server: LocalServer = setup[0]
	check(String(setup[2]["notice"]).contains("neueren Version"), "Meldung nennt den Grund")
	server.save_game()
	var kept: bool = false
	for file: String in _files():
		if file.begins_with("test.json.broken-"):
			kept = FileAccess.get_file_as_string(DIR + file).contains("99")
	check(kept, "der neuere Stand liegt unverändert daneben")
	server.free()
	_clean()


func test_autosave_after_interval() -> void:
	_clean()
	var setup: Array = _server()
	var server: LocalServer = setup[0]
	server.tick(LocalServer.AUTOSAVE_SECONDS - 1.0)
	check(not FileAccess.file_exists(PATH), "vor Ablauf nichts geschrieben")
	server.tick(2.0)
	check(FileAccess.file_exists(PATH), "nach Ablauf automatisch gespeichert")
	server.free()
	_clean()


func test_new_game_sets_old_save_aside() -> void:
	_clean()
	var setup: Array = _server()
	var server: LocalServer = setup[0]
	server.save_game()
	var aside: String = server.start_new_game()
	check(aside.get_file().begins_with("test.json.old-"), "alter Stand beiseitegelegt")
	check(not FileAccess.file_exists(PATH), "kein aktueller Stand mehr")
	check(server.save_game() == ERR_UNCONFIGURED, "bis zum Neustart wird nichts mehr geschrieben")
	server.free()
	_clean()


func test_unknown_placements_in_save_are_skipped() -> void:
	_clean()
	var data: Dictionary = {
		"format_version": 1, "game_hours": 2.0,
		"world": {"world_seed": 1, "drift_rounds": 0, "placements": {
			"base:gone_forever": {"present": true, "position": [0, 0, 0]},
			"base:berry_far": {"present": false},
		}},
		"players": {"local": {"needs": {"base:thirst": 12.0, "base:unknown": 3.0}, "journal": [{"text": 5}]}},
	}
	SaveGame.write_atomic(PATH, data)
	var setup: Array = _server()
	var server: LocalServer = setup[0]
	var ids: Array = (setup[2]["snapshot"]["world_items"] as Array).map(func(p: Dictionary) -> String: return p["id"])
	check(not ids.has("base:gone_forever"), "unbekannte Platzierung übersprungen")
	check(not ids.has("base:berry_far"), "gespeicherte Entfernung übernommen")
	var state: PlayerState = server.get_player_state(1)
	check(state.needs == {"base:thirst": 12.0}, "unbekanntes Bedürfnis fällt weg (war %s)" % state.needs)
	check(state.journal.is_empty(), "unbrauchbarer Tagebucheintrag fällt weg")
	server.free()
	_clean()
