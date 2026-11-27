extends TestCase
## Ereignis-Bus.

var _received: Array[Dictionary] = []


func _record(payload: Dictionary) -> void:
	_received.append(payload)


func test_subscriber_receives_payload() -> void:
	var bus := EventBus.new()
	bus.subscribe(&"core:tick", _record)
	bus.publish(&"core:tick", {"tick": 7})
	check(_received.size() == 1, "genau ein Aufruf")
	check(_received.size() == 1 and _received[0]["tick"] == 7, "Nutzdaten kommen an")


func test_other_events_are_not_delivered() -> void:
	var bus := EventBus.new()
	bus.subscribe(&"core:tick", _record)
	bus.publish(&"core:player_joined", {"player_id": 1})
	check(_received.is_empty(), "fremdes Ereignis erreicht den Handler nicht")


func test_unsubscribe_stops_delivery() -> void:
	var bus := EventBus.new()
	bus.subscribe(&"core:tick", _record)
	bus.unsubscribe(&"core:tick", _record)
	bus.publish(&"core:tick", {})
	check(_received.is_empty(), "nach dem Abmelden kein Aufruf mehr")


func test_payload_is_read_only_copy() -> void:
	var bus := EventBus.new()
	bus.subscribe(&"core:tick", _record)
	var original: Dictionary = {"tick": 1}
	bus.publish(&"core:tick", original)
	check(_received[0].is_read_only(), "Empfänger bekommt schreibgeschützte Daten")
	original["tick"] = 99
	check(_received[0]["tick"] == 1, "spätere Änderung am Original wirkt nicht")
