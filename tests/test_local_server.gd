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


## Server mit dem sauberen Test-Pack (nur base): Spieler startet bei (0, 40), base:berry_here
## liegt 1 m davor, base:berry_far weit weg, base:stone_here ist nicht essbar.
func _start_with_fixtures() -> Array:
	var server := LocalServer.new()
	server.packs_root = "res://tests/fixtures/server_packs/"
	var connection := LocalConnection.new(server)
	var welcome: Dictionary = connection.join()
	connection.snapshot_received.connect(_record)
	return [server, connection, welcome]


func _placement_ids(snapshot: Dictionary) -> Array:
	return (snapshot["world_items"] as Array).map(func(p: Dictionary) -> String: return p["id"])


func test_welcome_lists_items_and_placements() -> void:
	var setup: Array = _start_with_fixtures()
	var welcome: Dictionary = setup[2]
	var items: Array = welcome["items"]
	var berry: Dictionary = items.filter(func(i: Dictionary) -> bool: return i["id"] == "base:berry")[0]
	check(berry["edible"] == true and berry["name"] == "Beere", "Beere als essbar gemeldet")
	check(berry["visual"].ends_with("thing.tscn"), "Grafikpfad dabei")
	check(not berry.has("satisfies"), "Wirkung bleibt im Server")
	check(_placement_ids(welcome["snapshot"]).has("base:berry_here"), "Platzierung im ersten Snapshot")
	(setup[0] as LocalServer).free()


func test_eating_fills_need_and_removes_placement() -> void:
	var setup: Array = _start_with_fixtures()
	var server: LocalServer = setup[0]
	var connection: LocalConnection = setup[1]
	var eaten: Array[Dictionary] = []
	server.events.subscribe(LocalServer.EVENT_ITEM_EATEN, func(p: Dictionary) -> void: eaten.append(p))
	connection.send_input({"interact_target": "base:berry_here"})
	server.tick(DELTA)
	var thirst: float = server.get_player_state(1).needs["base:thirst"]
	check(thirst > 49.0 and thirst <= 50.0, "40 + 15, gedeckelt bei max 50 (war %.2f)" % thirst)
	check(not _placement_ids(_snapshots[-1]).has("base:berry_here"), "Beere ist weg")
	check(eaten.size() == 1 and eaten[0]["placement"] == "base:berry_here" and eaten[0]["item"] == "base:berry",
		"core:item_eaten mit Platzierung und Gegenstand")
	server.free()


func test_eating_is_refused_when_out_of_reach_unknown_or_inedible() -> void:
	var setup: Array = _start_with_fixtures()
	var server: LocalServer = setup[0]
	var connection: LocalConnection = setup[1]
	for target: String in ["base:berry_far", "base:nothing", "base:stone_here"]:
		connection.send_input({"interact_target": target})
		server.tick(DELTA)
	var thirst: float = server.get_player_state(1).needs["base:thirst"]
	check(thirst < 40.0, "kein Bedürfnis aufgefüllt (war %.2f)" % thirst)
	var ids: Array = _placement_ids(_snapshots[-1])
	check(ids.has("base:berry_far") and ids.has("base:stone_here"), "nichts entfernt")
	server.free()


func test_eaten_item_cannot_be_eaten_twice() -> void:
	var setup: Array = _start_with_fixtures()
	var server: LocalServer = setup[0]
	var connection: LocalConnection = setup[1]
	connection.send_input({"interact_target": "base:berry_here"})
	server.tick(DELTA)
	server.tick(60.0 * 60.0)  # eine Spielstunde später: -10 Durst
	var before: float = server.get_player_state(1).needs["base:thirst"]
	connection.send_input({"interact_target": "base:berry_here"})
	server.tick(DELTA)
	check(server.get_player_state(1).needs["base:thirst"] <= before, "zweites Essen wirkt nicht")
	server.free()


func test_eating_writes_journal_entry_for_the_eater_only() -> void:
	var server := LocalServer.new()
	server.packs_root = "res://tests/fixtures/server_packs/"
	var eater := LocalConnection.new(server)
	var eater_id: int = eater.join()["player_id"]
	var other := LocalConnection.new(server)
	var other_id: int = other.join()["player_id"]
	eater.snapshot_received.connect(_record)
	server.tick(DELTA)
	eater.send_input({"interact_target": "base:berry_here"})
	server.tick(DELTA)
	var journal: Array = server.get_player_state(eater_id).journal
	check(journal.size() == 1 and journal[0]["text"] == "Eine Beere, sauer.", "Eintrag mit dem Text aus dem Pack")
	check(journal.size() == 1 and journal[0]["source"] == "base:berry_here", "Quelle ist die Platzierung")
	check(server.get_player_state(other_id).journal.is_empty(), "der andere Spieler hat keinen Eintrag")
	check((_snapshots[-1]["journal"] as Array).size() == 1, "Eintrag im Snapshot des Essers")
	server.free()


func test_journal_fades_on_the_server_and_cannot_be_forged() -> void:
	var setup: Array = _start_with_fixtures()
	var server: LocalServer = setup[0]
	var connection: LocalConnection = setup[1]
	connection.send_input({"interact_target": "base:berry_here"})
	server.tick(DELTA)
	server.tick(24.0 * 60.0)  # 24 Spielstunden
	connection.send_input({"journal": [{"id": 9, "text": "gefälscht", "ink": 1.0}]})
	server.tick(DELTA)
	var journal: Array = server.get_player_state(1).journal
	check(journal.size() == 1, "kein gefälschter Eintrag")
	check(absf(float(journal[0]["ink"]) - 0.5) < 0.01, "Tinte nach 24 Spielstunden etwa halb (war %.3f)" % journal[0]["ink"])
	_snapshots[-1]["journal"][0]["ink"] = 1.0
	check(server.get_player_state(1).journal[0]["ink"] < 0.6, "Snapshot-Änderung erreicht den Server nicht")
	server.free()
