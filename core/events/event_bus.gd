class_name EventBus
extends RefCounted
## Ereignis-Bus der Simulation.
##
## Systeme melden sich für Ereignisse an und werden benachrichtigt, wenn eines
## veröffentlicht wird. Ereignisnamen tragen einen Namensraum: `pack:name`,
## z. B. `core:tick`. Jeder Empfänger bekommt eine schreibgeschützte Kopie der
## Nutzdaten, damit kein Empfänger sie für die anderen verändert.

var _subscribers: Dictionary = {}  # StringName -> Array[Callable]


## Meldet `handler` für `event` an. Der Handler bekommt ein Dictionary.
func subscribe(event: StringName, handler: Callable) -> void:
	if not _is_valid_name(event):
		push_error("Ereignisname ohne Namensraum: %s (erwartet pack:name)" % event)
		return
	var handlers: Array = _subscribers.get(event, [])
	if not handlers.has(handler):
		handlers.append(handler)
	_subscribers[event] = handlers


func unsubscribe(event: StringName, handler: Callable) -> void:
	var handlers: Array = _subscribers.get(event, [])
	handlers.erase(handler)


## Veröffentlicht `event` an alle angemeldeten Handler, in Anmelde-Reihenfolge.
func publish(event: StringName, payload: Dictionary = {}) -> void:
	if not _is_valid_name(event):
		push_error("Ereignisname ohne Namensraum: %s (erwartet pack:name)" % event)
		return
	var frozen: Dictionary = payload.duplicate(true)
	frozen.make_read_only()
	# Kopie der Liste: Handler dürfen sich während des Aufrufs abmelden.
	for handler: Callable in (_subscribers.get(event, []) as Array).duplicate():
		if handler.is_valid():
			handler.call(frozen)


func _is_valid_name(event: StringName) -> bool:
	var parts: PackedStringArray = String(event).split(":")
	return parts.size() == 2 and not parts[0].is_empty() and not parts[1].is_empty()
