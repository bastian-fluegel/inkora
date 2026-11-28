extends TestCase
## Notieren über den Server (ADR-008). Mit dem sauberen Test-Pack:
## Spieler startet bei (0, 40), base:berry_here liegt 1 m davor
## („direkt vor dir“), hat Fund- und Esstext.

const DELTA: float = 1.0 / 60.0

var _snapshots: Array[Dictionary] = []


func _record(snapshot: Dictionary) -> void:
	_snapshots.append(snapshot)


func _start() -> Array:
	var server := LocalServer.new()
	server.packs_root = "res://tests/fixtures/server_packs/"
	var connection := LocalConnection.new(server)
	connection.join()
	connection.snapshot_received.connect(_record)
	return [server, connection]


func _offer() -> Dictionary:
	return _snapshots[-1].get("note_offer", {})


func test_eating_offers_a_moment_but_writes_nothing() -> void:
	var setup: Array = _start()
	var server: LocalServer = setup[0]
	var connection: LocalConnection = setup[1]
	server.tick(DELTA)
	connection.send_input({"interact_target": "base:berry_here"})
	server.tick(DELTA)
	check(server.get_player_state(1).journal.is_empty(), "ohne Notieren kein Eintrag (Kernregel)")
	check(_offer().get("label") == "Gegessen: Beere · direkt vor dir", "Angebot nennt Art, Gegenstand und Ort (war %s)" % _offer().get("label"))
	check(not _offer().has("text"), "der Text bleibt bis zum Notieren im Server")
	server.free()


func test_noting_writes_entry_for_this_player_only() -> void:
	var server := LocalServer.new()
	server.packs_root = "res://tests/fixtures/server_packs/"
	var writer := LocalConnection.new(server)
	var writer_id: int = writer.join()["player_id"]
	var other := LocalConnection.new(server)
	var other_id: int = other.join()["player_id"]
	writer.snapshot_received.connect(_record)
	server.tick(DELTA)
	writer.send_input({"interact_target": "base:berry_here"})
	server.tick(DELTA)
	writer.send_input({"note_offer": int(_offer()["id"])})
	server.tick(DELTA)
	var journal: Array = server.get_player_state(writer_id).journal
	check(journal.size() == 1 and journal[0]["text"] == "Eine Beere, sauer.", "Eintrag mit dem Esstext aus dem Pack")
	check(journal.size() == 1 and journal[0]["kind"] == "eat" and journal[0]["source"] == "base:berry_here",
		"Art und Quelle gespeichert")
	check(journal.size() == 1 and journal[0]["place"] == "direkt vor dir", "Ort gespeichert")
	check(server.get_player_state(other_id).journal.is_empty(), "der andere Spieler hat keinen Eintrag")
	check(not String(_offer().get("label", "")).contains("Beere"),
		"Beeren-Angebot nach dem Notieren weg (danach darf der Stein daneben kommen)")
	server.free()


func test_finding_offers_a_moment_once() -> void:
	var setup: Array = _start()
	var server: LocalServer = setup[0]
	server.tick(DELTA)
	check(_offer().get("label") == "Gefunden: Beere · direkt vor dir", "Fund in 1 m Nähe wird angeboten")
	server.tick(10.0)  # Angebot läuft ab (8 s)
	check(_offer().is_empty(), "nach 8 Sekunden abgelaufen")
	server.tick(DELTA)
	check(_offer().get("label") == "Gefunden: Stein", "jetzt kommt der wartende Stein daneben (war %s)" % _offer().get("label"))
	server.tick(10.0)
	server.tick(DELTA)
	check(_offer().is_empty(), "die Beere wird nicht noch einmal angeboten")
	server.free()


func test_expired_or_wrong_offer_cannot_be_noted() -> void:
	var setup: Array = _start()
	var server: LocalServer = setup[0]
	var connection: LocalConnection = setup[1]
	server.tick(DELTA)
	var offer_id: int = int(_offer()["id"])
	connection.send_input({"note_offer": offer_id + 7})
	server.tick(DELTA)
	check(server.get_player_state(1).journal.is_empty(), "falsche Angebots-ID schreibt nichts")
	server.tick(10.0)
	connection.send_input({"note_offer": offer_id})
	server.tick(DELTA)
	check(server.get_player_state(1).journal.is_empty(), "abgelaufenes Angebot schreibt nichts")
	server.free()


func test_journal_fades_on_the_server_and_cannot_be_forged() -> void:
	var setup: Array = _start()
	var server: LocalServer = setup[0]
	var connection: LocalConnection = setup[1]
	server.tick(DELTA)
	connection.send_input({"note_offer": int(_offer()["id"])})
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


func test_walking_back_to_the_place_refreshes_the_entry() -> void:
	var setup: Array = _start()
	var server: LocalServer = setup[0]
	var connection: LocalConnection = setup[1]
	server.tick(DELTA)
	connection.send_input({"note_offer": int(_offer()["id"])})
	server.tick(DELTA)
	server.tick(24.0 * 60.0)  # 24 Spielstunden am selben Fleck: kein neuer Besuch
	check(absf(float(server.get_player_state(1).journal[0]["ink"]) - 0.5) < 0.01, "halb verblasst")
	for i: int in range(120):  # 2 s rückwärts gehen, etwa 7 m weg
		connection.send_input({"move": Vector2(0.0, 1.0)})
		server.tick(DELTA)
	check(server.get_player_state(1).position.z > 45.0, "weggegangen (z war %.1f)" % server.get_player_state(1).position.z)
	for i: int in range(150):  # zurück zur Beere
		connection.send_input({"move": Vector2(0.0, -1.0)})
		server.tick(DELTA)
	var ink: float = server.get_player_state(1).journal[0]["ink"]
	check(ink > 0.99, "zurück am Ort: Tinte wieder frisch (war %.3f)" % ink)
	server.free()


func test_unnoted_far_item_drifts_on_the_server() -> void:
	var setup: Array = _start()
	var server: LocalServer = setup[0]
	var moved: Array[Dictionary] = []
	server.events.subscribe(DriftSystem.EVENT_ITEM_DRIFTED, func(p: Dictionary) -> void: moved.append(p))
	server.tick(DELTA)
	var start: Vector3 = _snapshots[-1]["world_items"].filter(
		func(p: Dictionary) -> bool: return p["id"] == "base:berry_far")[0]["position"]
	for i: int in range(10):
		server.tick(DriftSystem.DRIFT_INTERVAL_HOURS * WorldClock.SECONDS_PER_GAME_HOUR)
	var now: Vector3 = _snapshots[-1]["world_items"].filter(
		func(p: Dictionary) -> bool: return p["id"] == "base:berry_far")[0]["position"]
	check(now != start, "die ferne, nicht notierte Beere ist gewandert")
	check(Vector2(now.x - 50.0, now.z).length() <= 5.001, "im Radius 5 um den Ursprung")
	check(moved.size() > 0 and moved.all(func(p: Dictionary) -> bool: return p["placement"] == "base:berry_far"),
		"nur die ferne Beere wandert (die nahen sind in Sicht)")
	check(not _snapshots[-1].has("drift_radius") and not _snapshots[-1]["world_items"][0].has("drift_radius"),
		"der Client erfährt nicht, was wandern kann")
	server.free()
