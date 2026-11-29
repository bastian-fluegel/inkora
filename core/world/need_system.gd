class_name NeedSystem
extends RefCounted
## Mechanik der Bedürfnisse (ADR-005). Welche es gibt, bestimmen die Packs.
##
## Jedes Bedürfnis sinkt pro Spielstunde um `decay_per_hour` und bleibt bei 0
## stehen. Fällt es unter `critical_below`, wird einmal `core:need_critical`
## veröffentlicht.

## Ein Bedürfnis ist kritisch geworden.
## Nutzdaten: {"player_id": int, "need": String, "value": float}.
const EVENT_NEED_CRITICAL: StringName = &"core:need_critical"

var _registry: Registry
var _events: EventBus


func _init(registry: Registry, events: EventBus) -> void:
	_registry = registry
	_events = events


## Startwerte aller bekannten Bedürfnisse für einen neuen Spieler.
func initial_needs() -> Dictionary:
	var needs: Dictionary = {}
	for id: String in _registry.ids(InkoraApi.CATEGORY_NEEDS):
		needs[id] = float(_registry.get_entry(InkoraApi.CATEGORY_NEEDS, id)["start"])
	return needs


## Definitionen für den Client: Name, Höchstwert, Schwelle. Sortiert nach ID.
func definitions_for_client() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in _registry.ids(InkoraApi.CATEGORY_NEEDS):
		var definition: Dictionary = _registry.get_entry(InkoraApi.CATEGORY_NEEDS, id)
		result.append({
			"id": id,
			"name": definition["name"],
			"max": definition["max"],
			"critical_below": definition["critical_below"],
			"color": definition.get("color", "#efd29b"),
			"warning": definition.get("warning", ""),
		})
	return result


## Füllt ein Bedürfnis um `amount` auf, höchstens bis zum Höchstwert.
func satisfy(state: PlayerState, need_id: String, amount: float) -> void:
	var definition: Dictionary = _registry.get_entry(InkoraApi.CATEGORY_NEEDS, need_id)
	if definition.is_empty() or not state.needs.has(need_id):
		return
	state.needs[need_id] = clampf(state.needs[need_id] + amount, 0.0, float(definition["max"]))


## Lässt die Bedürfnisse eines Spielers um `seconds` echte Zeit sinken.
func update(player_id: int, state: PlayerState, seconds: float) -> void:
	var hours: float = WorldClock.to_game_hours(seconds)
	for id: String in state.needs:
		var definition: Dictionary = _registry.get_entry(InkoraApi.CATEGORY_NEEDS, id)
		if definition.is_empty():
			continue
		var before: float = state.needs[id]
		var after: float = maxf(before - float(definition["decay_per_hour"]) * hours, 0.0)
		state.needs[id] = after
		var threshold: float = definition["critical_below"]
		if before >= threshold and after < threshold:
			_events.publish(EVENT_NEED_CRITICAL, {"player_id": player_id, "need": id, "value": after})
