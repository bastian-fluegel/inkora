extends TestCase
## Bemerkenswerte Momente anbieten und notieren (ADR-008), ohne Server.

const SECOND: float = 1.0 / WorldClock.SECONDS_PER_GAME_HOUR

var _written: Array[Dictionary] = []


func _setup() -> Array:
	var registry := Registry.new()
	registry.register(InkoraApi.CATEGORY_ITEMS, {
		"id": "t:apple", "name": "Apfel", "satisfies": {"t:food": 5.0}, "visual": "",
		"journal_on_find": "Gefunden.", "journal_on_eat": "Gegessen.",
	})
	registry.register(InkoraApi.CATEGORY_ITEMS, {"id": "t:pebble", "name": "Kiesel", "satisfies": {}, "visual": ""})
	var events := EventBus.new()
	events.subscribe(JournalSystem.EVENT_ENTRY_WRITTEN, func(p: Dictionary) -> void: _written.append(p))
	return [NoteOffers.new(registry, JournalSystem.new(events)), PlayerState.new()]


func _placement(item: String, position: Vector3, place: String = "") -> Dictionary:
	return {"id": "t:%s_here" % item.get_slice(":", 1), "item": item, "position": position, "place": place}


func test_find_is_offered_only_when_near() -> void:
	var setup: Array = _setup()
	var offers: NoteOffers = setup[0]
	var state: PlayerState = setup[1]
	var apple: Dictionary = _placement("t:apple", Vector3(10, 0, 0), "am Bach")
	offers.check_finds(state, [apple], 0.0)
	check(state.note_offer.is_empty(), "10 m entfernt: kein Angebot")
	state.position = Vector3(7, 0, 0)
	offers.check_finds(state, [apple], 0.0)
	check(state.note_offer.get("kind") == "find" and state.note_offer.get("label") == "Gefunden: Apfel · am Bach",
		"3 m entfernt: Fund angeboten")


func test_second_find_waits_instead_of_being_lost() -> void:
	var setup: Array = _setup()
	var offers: NoteOffers = setup[0]
	var state: PlayerState = setup[1]
	var first: Dictionary = _placement("t:apple", Vector3(1, 0, 0))
	var second: Dictionary = first.duplicate()
	second["id"] = "t:apple_there"
	offers.check_finds(state, [first, second], 0.0)
	check(state.note_offer.get("source") == "t:apple_here", "erster Fund wird angeboten")
	offers.check_finds(state, [first, second], 1.0 * SECOND)
	check(state.note_offer.get("source") == "t:apple_here", "zweiter verdrängt ihn nicht")
	offers.expire(state, 9.0 * SECOND)
	offers.check_finds(state, [first, second], 9.0 * SECOND)
	check(state.note_offer.get("source") == "t:apple_there", "danach kommt der zweite an die Reihe")


func test_items_without_text_offer_nothing() -> void:
	var setup: Array = _setup()
	var offers: NoteOffers = setup[0]
	var state: PlayerState = setup[1]
	offers.check_finds(state, [_placement("t:pebble", Vector3.ZERO)], 0.0)
	check(state.note_offer.is_empty(), "Kiesel ohne Fundtext: kein Angebot")


func test_each_moment_is_offered_once() -> void:
	var setup: Array = _setup()
	var offers: NoteOffers = setup[0]
	var state: PlayerState = setup[1]
	var apple: Dictionary = _placement("t:apple", Vector3.ZERO)
	offers.check_finds(state, [apple], 0.0)
	var first_id: int = state.note_offer["id"]
	state.note_offer = {}
	offers.check_finds(state, [apple], 0.0)
	check(state.note_offer.is_empty(), "derselbe Fund kommt nicht wieder")
	offers.offer_eat(state, apple, 0.0)
	check(state.note_offer.get("kind") == "eat" and int(state.note_offer["id"]) > first_id,
		"Essen ist ein eigener Moment mit neuer ID")


func test_offer_expires_after_eight_seconds() -> void:
	var setup: Array = _setup()
	var offers: NoteOffers = setup[0]
	var state: PlayerState = setup[1]
	offers.check_finds(state, [_placement("t:apple", Vector3.ZERO)], 0.0)
	offers.expire(state, 7.0 * SECOND)
	check(not state.note_offer.is_empty(), "nach 7 s noch da")
	offers.expire(state, 9.0 * SECOND)
	check(state.note_offer.is_empty(), "nach 9 s abgelaufen")


func test_take_note_needs_the_current_offer() -> void:
	var setup: Array = _setup()
	var offers: NoteOffers = setup[0]
	var state: PlayerState = setup[1]
	offers.check_finds(state, [_placement("t:apple", Vector3(1, 0, 1), "am Bach")], 0.0)
	var offer_id: int = state.note_offer["id"]
	check(not offers.take_note(1, state, offer_id + 1, 0.0), "falsche ID: nein")
	check(not offers.take_note(1, state, offer_id, 9.0 * SECOND), "zu spät: nein")
	check(state.journal.is_empty(), "bis hier kein Eintrag")
	check(offers.take_note(1, state, offer_id, 2.0 * SECOND), "rechtzeitig mit richtiger ID: ja")
	check(state.journal.size() == 1 and state.journal[0]["text"] == "Gefunden.", "Eintrag mit Fundtext")
	check(state.journal.size() == 1 and state.journal[0]["position"] == Vector3(1, 0, 1)
		and state.journal[0]["place"] == "am Bach", "Eintrag kennt Ort und Position")
	check(state.note_offer.is_empty(), "Angebot verbraucht")
	check(_written.size() == 1 and _written[0]["kind"] == "find", "Ereignis mit Art")


func test_client_view_hides_text_and_shows_time_left() -> void:
	var setup: Array = _setup()
	var offers: NoteOffers = setup[0]
	var state: PlayerState = setup[1]
	offers.check_finds(state, [_placement("t:apple", Vector3.ZERO)], 0.0)
	var view: Dictionary = NoteOffers.for_client(state.note_offer, 3.0 * SECOND)
	check(view.keys() == ["id", "label", "seconds_left"], "nur ID, Beschriftung, Restzeit (war %s)" % [view.keys()])
	check(absf(float(view["seconds_left"]) - 5.0) < 0.01, "5 Sekunden übrig")
