extends TestCase
## Wiederbesuch frischt auf (ADR-008, M2 Schritt 2), ohne Server.

const HOUR: float = WorldClock.SECONDS_PER_GAME_HOUR
const PLACE := Vector3(10.0, 2.0, 10.0)

var _refreshed: Array[Dictionary] = []


func _setup() -> Array:
	var events := EventBus.new()
	events.subscribe(JournalSystem.EVENT_ENTRY_REFRESHED, func(p: Dictionary) -> void: _refreshed.append(p))
	var journal := JournalSystem.new(events)
	var state := PlayerState.new()
	state.position = Vector3(50.0, 0.0, 50.0)  # weit weg vom Ort
	journal.write(4, state, {"text": "Hier war etwas.", "position": PLACE}, 0.0)
	journal.update(state, HOUR * 24.0)  # halb verblasst
	return [journal, state]


func test_far_away_nothing_happens() -> void:
	var setup: Array = _setup()
	var journal: JournalSystem = setup[0]
	var state: PlayerState = setup[1]
	journal.refresh_nearby(4, state)
	check(is_equal_approx(state.journal[0]["ink"], 0.5), "weit weg: Tinte bleibt halb")
	check(_refreshed.is_empty(), "kein Ereignis")


func test_visit_refreshes_ink_and_reports_once() -> void:
	var setup: Array = _setup()
	var journal: JournalSystem = setup[0]
	var state: PlayerState = setup[1]
	state.position = PLACE + Vector3(2.0, 5.0, 0.0)  # 2 m daneben, Höhe egal
	journal.refresh_nearby(4, state)
	check(state.journal[0]["ink"] == 1.0, "am Ort: Tinte wieder frisch")
	check(_refreshed.size() == 1 and _refreshed[0]["player_id"] == 4
		and is_equal_approx(_refreshed[0]["ink_before"], 0.5), "core:journal_entry_refreshed mit altem Stand")
	journal.update(state, HOUR * 6.0)
	journal.refresh_nearby(4, state)
	check(state.journal[0]["ink"] < 1.0, "stehen bleiben frischt nicht ständig auf")
	check(_refreshed.size() == 1, "kein zweites Ereignis ohne neuen Besuch")


func test_leaving_and_returning_counts_as_new_visit() -> void:
	var setup: Array = _setup()
	var journal: JournalSystem = setup[0]
	var state: PlayerState = setup[1]
	state.position = PLACE
	journal.refresh_nearby(4, state)
	journal.update(state, HOUR * 12.0)
	state.position = PLACE + Vector3(20.0, 0.0, 0.0)
	journal.refresh_nearby(4, state)
	state.position = PLACE
	journal.refresh_nearby(4, state)
	check(state.journal[0]["ink"] == 1.0, "wiedergekommen: wieder frisch")
	check(_refreshed.size() == 2, "zwei Besuche, zwei Ereignisse")


func test_even_faded_entries_come_back_at_the_place() -> void:
	var setup: Array = _setup()
	var journal: JournalSystem = setup[0]
	var state: PlayerState = setup[1]
	journal.update(state, HOUR * 100.0)
	check(state.journal[0]["ink"] == 0.0, "ganz verblasst")
	state.position = PLACE
	journal.refresh_nearby(4, state)
	check(state.journal[0]["ink"] == 1.0, "der Ort erinnert: wieder lesbar")


func test_entries_without_place_are_untouched() -> void:
	var setup: Array = _setup()
	var journal: JournalSystem = setup[0]
	var state: PlayerState = setup[1]
	journal.write(4, state, {"text": "Ohne Ort."}, 0.0)
	journal.update(state, HOUR * 24.0)
	state.position = PLACE
	journal.refresh_nearby(4, state)
	check(is_equal_approx(state.journal[1]["ink"], 0.5), "Eintrag ohne Position bleibt, wie er ist")
