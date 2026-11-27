extends TestCase
## Server = Wahrheit, Client = Wahrnehmung (Regel 1, ADR-004).
## Beweist: Der Client kann den Zustand nur über Eingaben beeinflussen,
## und nur der Takt des Servers ändert ihn.

const DELTA: float = 1.0 / 60.0

var _snapshots: Array[Dictionary] = []


func _record(snapshot: Dictionary) -> void:
	_snapshots.append(snapshot)


func _start() -> Array:
	var server := LocalServer.new()
	var connection := LocalConnection.new(server)
	var welcome: Dictionary = connection.join()
	connection.snapshot_received.connect(_record)
	return [server, connection, welcome["player_id"]]


func test_input_alone_changes_nothing() -> void:
	var setup: Array = _start()
	var server: LocalServer = setup[0]
	var connection: LocalConnection = setup[1]
	var before: Vector3 = server.get_player_state(setup[2]).position
	connection.send_input({"move": Vector2(0.0, -1.0)})
	check(server.get_player_state(setup[2]).position == before, "ohne Takt keine Änderung")
	server.tick(DELTA)
	check(server.get_player_state(setup[2]).position != before, "erst der Takt bewegt")
	server.free()


func test_changing_a_snapshot_does_not_reach_the_server() -> void:
	var setup: Array = _start()
	var server: LocalServer = setup[0]
	server.tick(DELTA)
	var truth: Vector3 = server.get_player_state(setup[2]).position
	_snapshots[0]["position"] = Vector3(999.0, 999.0, 999.0)
	check(server.get_player_state(setup[2]).position == truth, "Snapshot ist eine Kopie")
	server.free()


func test_welcome_is_a_copy() -> void:
	var server := LocalServer.new()
	var connection := LocalConnection.new(server)
	var welcome: Dictionary = connection.join()
	var truth: Vector3 = server.get_player_state(welcome["player_id"]).position
	(welcome["snapshot"] as Dictionary)["position"] = Vector3(5.0, 500.0, 5.0)
	check(server.get_player_state(welcome["player_id"]).position == truth,
		"Begrüßung ist eine Kopie")
	server.free()


func test_forged_fields_are_ignored() -> void:
	var setup: Array = _start()
	var server: LocalServer = setup[0]
	var connection: LocalConnection = setup[1]
	connection.send_input({
		"position": Vector3(0.0, 500.0, 0.0),
		"velocity": Vector3(0.0, 100.0, 0.0),
		"on_floor": false,
		"needs": {"inkora:satiety": 100.0},
	})
	server.tick(DELTA)
	var state: PlayerState = server.get_player_state(setup[2])
	check(state.position.y < 50.0, "Position lässt sich nicht setzen")
	check(state.velocity.y < 1.0, "Geschwindigkeit lässt sich nicht setzen")
	check(state.needs["inkora:satiety"] < 80.0, "Bedürfnisse lassen sich nicht setzen")
	server.free()


func test_needs_come_from_pack_and_sink_per_tick() -> void:
	var server := LocalServer.new()
	var connection := LocalConnection.new(server)
	var welcome: Dictionary = connection.join()
	connection.snapshot_received.connect(_record)
	var definitions: Array = welcome["needs"]
	check(definitions.size() == 1 and definitions[0]["id"] == "inkora:satiety",
		"Begrüßung nennt die Sättigung aus dem Pack")
	check((welcome["snapshot"] as Dictionary)["needs"] == {"inkora:satiety": 80.0},
		"Startwert 80 aus needs.json")
	for i: int in range(60):
		server.tick(1.0)  # 60 Sekunden echte Zeit = 1 Spielstunde
	var value: float = _snapshots[-1]["needs"]["inkora:satiety"]
	check(is_equal_approx(value, 76.0), "nach 1 Spielstunde 4 weniger (war %.3f)" % value)
	check(server.load_report.errors.is_empty(), "Basisspiel lädt ohne Fehler")
	server.free()


func test_oversized_move_is_clamped() -> void:
	var setup: Array = _start()
	var server: LocalServer = setup[0]
	var connection: LocalConnection = setup[1]
	var start: Vector3 = server.get_player_state(setup[2]).position
	for i: int in range(60):
		connection.send_input({"move": Vector2(0.0, -1000.0), "sprint": true})
		server.tick(DELTA)
	var travelled: float = start.distance_to(server.get_player_state(setup[2]).position)
	check(travelled <= PlayerMotion.SPRINT_SPEED * 1.0 + 1.0,
		"nicht schneller als Rennen (%.1f m in 1 s)" % travelled)
	server.free()


func test_invalid_values_are_rejected() -> void:
	var setup: Array = _start()
	var server: LocalServer = setup[0]
	var connection: LocalConnection = setup[1]
	connection.send_input({"move": Vector2(NAN, INF), "yaw": "links", "jump": "ja"})
	server.tick(DELTA)
	var state: PlayerState = server.get_player_state(setup[2])
	check(state.position.is_finite(), "keine ungültigen Zahlen im Zustand")
	check(state.on_floor, "Text statt bool löst keinen Sprung aus")
	server.free()


func test_tick_is_published_and_snapshots_follow() -> void:
	var setup: Array = _start()
	var server: LocalServer = setup[0]
	var ticks: Array[int] = []
	server.events.subscribe(LocalServer.EVENT_TICK, func(p: Dictionary) -> void: ticks.append(p["tick"]))
	server.tick(DELTA)
	server.tick(DELTA)
	check(ticks == [1, 2], "core:tick kommt pro Takt mit fortlaufender Nummer")
	check(_snapshots.size() == 2, "pro Takt ein Snapshot")
	check(_snapshots.size() == 2 and _snapshots[1]["tick"] == 2, "Snapshot trägt die Taktnummer")
	server.free()


func test_client_code_never_touches_truth() -> void:
	# Architektur-Wache: Kein Client-Skript darf Wahrheits-Typen verwenden.
	var forbidden: PackedStringArray = ["PlayerState", "PlayerMotion", "get_player_state", "receive_input", ".tick("]
	for path: String in _scripts_in("res://client/"):
		var source: String = FileAccess.get_file_as_string(path)
		for word: String in forbidden:
			check(not source.contains(word), "%s verwendet %s" % [path, word])


func _scripts_in(dir_path: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for file: String in DirAccess.get_files_at(dir_path):
		if file.ends_with(".gd"):
			result.append(dir_path + file)
	for sub: String in DirAccess.get_directories_at(dir_path):
		result.append_array(_scripts_in(dir_path + sub + "/"))
	return result
