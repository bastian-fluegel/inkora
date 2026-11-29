extends TestCase
## Bedürfnisse sinken mit der Spielzeit, bleiben bei 0 stehen und melden
## einmal, wenn sie kritisch werden.

const HOUR: float = WorldClock.SECONDS_PER_GAME_HOUR

var _critical: Array[Dictionary] = []


func _system() -> NeedSystem:
	var registry := Registry.new()
	registry.register(InkoraApi.CATEGORY_NEEDS, {
		"id": "test:food", "name": "Essen", "max": 100.0, "start": 30.0,
		"decay_per_hour": 4.0, "critical_below": 20.0,
	})
	var events := EventBus.new()
	events.subscribe(NeedSystem.EVENT_NEED_CRITICAL, func(p: Dictionary) -> void: _critical.append(p))
	return NeedSystem.new(registry, events)


func _player(system: NeedSystem) -> PlayerState:
	var state := PlayerState.new()
	state.needs = system.initial_needs()
	return state


func test_starts_with_start_value() -> void:
	var state: PlayerState = _player(_system())
	check(state.needs == {"test:food": 30.0}, "Startwert aus der Definition")


func test_decays_per_game_hour() -> void:
	var system: NeedSystem = _system()
	var state: PlayerState = _player(system)
	for i: int in range(60):
		system.update(1, state, HOUR / 60.0)
	check(is_equal_approx(state.needs["test:food"], 26.0), "nach 1 Spielstunde 4 weniger (war %.3f)" % state.needs["test:food"])


func test_stops_at_zero() -> void:
	var system: NeedSystem = _system()
	var state: PlayerState = _player(system)
	system.update(1, state, HOUR * 100.0)
	check(state.needs["test:food"] == 0.0, "nicht unter 0")


func test_critical_is_reported_once() -> void:
	var system: NeedSystem = _system()
	var state: PlayerState = _player(system)
	system.update(7, state, HOUR * 2.0)   # 30 → 22, noch nicht kritisch
	check(_critical.is_empty(), "über der Schwelle keine Meldung")
	system.update(7, state, HOUR * 1.0)   # 22 → 18, kritisch
	system.update(7, state, HOUR * 1.0)   # 18 → 14, bleibt kritisch
	check(_critical.size() == 1, "genau eine Meldung beim Unterschreiten (waren %d)" % _critical.size())
	check(_critical.size() == 1 and _critical[0]["player_id"] == 7 and _critical[0]["need"] == "test:food",
		"Meldung nennt Spieler und Bedürfnis")


func test_client_definitions_contain_only_display_fields() -> void:
	var definitions: Array[Dictionary] = _system().definitions_for_client()
	check(definitions.size() == 1, "eine Definition")
	check(definitions[0].keys() == ["id", "name", "max", "critical_below", "color", "warning"],
		"nur Anzeige-Felder (war %s)" % [definitions[0].keys()])
