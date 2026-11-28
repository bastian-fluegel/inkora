extends TestCase
## Tagebuch: Einträge schreiben, Tinte verblassen lassen (ADR-007).

const HOUR: float = WorldClock.SECONDS_PER_GAME_HOUR

var _written: Array[Dictionary] = []


func _journal() -> JournalSystem:
	var events := EventBus.new()
	events.subscribe(JournalSystem.EVENT_ENTRY_WRITTEN, func(p: Dictionary) -> void: _written.append(p))
	return JournalSystem.new(events)


func test_write_creates_fresh_entry_and_event() -> void:
	var journal: JournalSystem = _journal()
	var state := PlayerState.new()
	var entry_id: int = journal.write(3, state, {"text": "Ein Satz.", "kind": "find", "source": "test:here", "place": "am Bach", "position": Vector3(1, 2, 3)}, 2.5)
	check(state.journal.size() == 1, "ein Eintrag")
	var entry: Dictionary = state.journal[0]
	check(entry["id"] == entry_id and entry["text"] == "Ein Satz.", "ID und Text")
	check(entry["ink"] == 1.0 and entry["written_at"] == 2.5 and entry["source"] == "test:here",
		"frische Tinte, Zeitpunkt und Quelle")
	check(entry["kind"] == "find" and entry["place"] == "am Bach" and entry["position"] == Vector3(1, 2, 3),
		"Art, Ort und Position gespeichert")
	check(_written.size() == 1 and _written[0]["player_id"] == 3 and _written[0]["entry_id"] == entry_id,
		"core:journal_entry_written mit Spieler und Eintrag")


func test_ids_count_up() -> void:
	var journal: JournalSystem = _journal()
	var state := PlayerState.new()
	journal.write(1, state, {"text": "eins"}, 0.0)
	journal.write(1, state, {"text": "zwei"}, 0.0)
	check(state.journal[0]["id"] == 1 and state.journal[1]["id"] == 2, "fortlaufende IDs")


func test_ink_fades_over_48_game_hours() -> void:
	var journal: JournalSystem = _journal()
	var state := PlayerState.new()
	journal.write(1, state, {"text": "Text"}, 0.0)
	journal.update(state, HOUR * 24.0)
	check(is_equal_approx(state.journal[0]["ink"], 0.5), "nach 24 Spielstunden halb verblasst (war %.3f)" % state.journal[0]["ink"])
	journal.update(state, HOUR * 30.0)
	check(state.journal[0]["ink"] == 0.0, "nach 48 Spielstunden ganz verblasst, nicht darunter")
	check(state.journal[0]["text"] == "Text", "der Eintrag bleibt bestehen")


func test_long_text_is_cut() -> void:
	var journal: JournalSystem = _journal()
	var state := PlayerState.new()
	journal.write(1, state, {"text": "x".repeat(JournalSystem.MAX_TEXT_LENGTH + 50)}, 0.0)
	check((state.journal[0]["text"] as String).length() == JournalSystem.MAX_TEXT_LENGTH, "auf Höchstlänge gekürzt")


func test_clock_format() -> void:
	check(WorldClock.format(0.0) == "Tag 1, 08:00", "Start um 08:00 (war %s)" % WorldClock.format(0.0))
	check(WorldClock.format(1.25) == "Tag 1, 09:15", "plus 1¼ Stunden")
	check(WorldClock.format(17.0) == "Tag 2, 01:00", "über Mitternacht")
