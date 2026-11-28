class_name LocalServer
extends Node
## Eingebauter Server: hält die Wahrheit und führt den Takt (ADR-004).
##
## Läuft im selben Prozess wie der Client, auch im Einzelspieler. Beim ersten
## Spieler lädt er die Packs und legt die Gegenstände in die Welt. Pro
## Physik-Tick (60 Hz) wendet er die zuletzt erhaltenen Eingaben an (Bewegung,
## Essen, Notieren), bietet bemerkenswerte Momente zum Notieren an, lässt
## Bedürfnisse sinken und Tinte verblassen, veröffentlicht `core:tick` auf dem
## Ereignis-Bus und schickt jedem Spieler einen Snapshot.

## Ereignis pro Takt. Nutzdaten: {"tick": int, "delta": float}.
const EVENT_TICK: StringName = &"core:tick"
## Ein Spieler ist beigetreten. Nutzdaten: {"player_id": int}.
const EVENT_PLAYER_JOINED: StringName = &"core:player_joined"
## Ein Spieler hat etwas gegessen.
## Nutzdaten: {"player_id": int, "item": String, "placement": String}.
const EVENT_ITEM_EATEN: StringName = &"core:item_eaten"

## Startpunkt neuer Spieler (x, z); die Höhe ergibt sich aus dem Gelände.
const SPAWN_XZ: Vector2 = Vector2(0.0, 40.0)
## Um den Startplatz und um Platzierungen wächst nichts (ADR-009).
const SPAWN_CLEAR: float = 6.0
const ITEM_CLEAR: float = 2.5

## Seed der Welt. Später aus dem gespeicherten Weltzustand.
var world_seed: int = 1
## Ordner, aus dem die Packs geladen werden.
var packs_root: String = "res://packs/"
var events: EventBus = EventBus.new()
var registry: Registry = Registry.new()
## Bericht des letzten Pack-Ladens (geladene Packs, Fehler, Hinweise).
var load_report: PackLoader.Report

var _world: WorldState
var _needs: NeedSystem
var _journal: JournalSystem
var _offers: NoteOffers
var _drift: DriftSystem
## Spielstunde, zu der die Welt das nächste Mal driften darf.
var _next_drift_at: float = DriftSystem.DRIFT_INTERVAL_HOURS
## Vergangene Spielstunden seit Serverstart.
var _game_hours: float = 0.0
var _tick: int = 0
var _next_player_id: int = 1
var _players: Dictionary = {}       # player_id -> PlayerState
var _inputs: Dictionary = {}        # player_id -> PlayerInput (zuletzt erhalten)
var _connections: Dictionary = {}   # player_id -> LocalConnection


func _init() -> void:
	# Erst nach den Eingaben des Clients im selben Physik-Tick rechnen.
	process_physics_priority = 100


func _physics_process(delta: float) -> void:
	tick(delta)


## Aktueller Takt seit Serverstart.
func current_tick() -> int:
	return _tick


## Vergangene Spielstunden seit Serverstart.
func game_hours() -> float:
	return _game_hours


## Meldet einen Spieler an und gibt die Begrüßung für den Client zurück.
func add_player(connection: LocalConnection) -> Dictionary:
	_ensure_world()
	var player_id: int = _next_player_id
	_next_player_id += 1

	var state := PlayerState.new()
	var ground: float = _world.terrain.height_at(SPAWN_XZ.x, SPAWN_XZ.y)
	state.position = Vector3(SPAWN_XZ.x, ground, SPAWN_XZ.y)
	state.on_floor = true
	state.needs = _needs.initial_needs()
	_players[player_id] = state
	_inputs[player_id] = PlayerInput.new()
	_connections[player_id] = connection

	events.publish(EVENT_PLAYER_JOINED, {"player_id": player_id})
	return {
		"player_id": player_id,
		"world_seed": world_seed,
		"needs": _needs.definitions_for_client(),
		"items": _item_definitions_for_client(),
		"plant_types": _plant_definitions_for_client(),
		"plants": _world.plants(),
		"snapshot": PlayerSnapshot.to_dict(_tick, player_id, state, _world.items(), _game_hours),
	}


## Lädt beim ersten Bedarf Packs, Gelände und Gegenstände.
func _ensure_world() -> void:
	if _world != null:
		return
	load_report = PackLoader.load_packs(packs_root, registry)
	for note: String in load_report.notes:
		print(note)
	for error: String in load_report.errors:
		push_warning(error)
	_needs = NeedSystem.new(registry, events)
	_journal = JournalSystem.new(events)
	_offers = NoteOffers.new(registry, _journal)
	_drift = DriftSystem.new(events)
	_world = WorldState.new(world_seed)
	_world.place_items(registry)
	_world.place_plants(registry, SPAWN_XZ, SPAWN_CLEAR, ITEM_CLEAR)


## Nimmt eine Eingabe entgegen. Wirkt erst beim nächsten Takt.
func receive_input(player_id: int, data: Dictionary) -> void:
	if not _players.has(player_id):
		return
	var input: PlayerInput = PlayerInput.from_dict(data)
	# Einmalige Wünsche gehen nicht verloren, wenn zwei Eingaben vor einem Takt kommen.
	var previous: PlayerInput = _inputs[player_id]
	input.jump = input.jump or previous.jump
	if input.interact_target.is_empty():
		input.interact_target = previous.interact_target
	if input.note_offer == 0:
		input.note_offer = previous.note_offer
	_inputs[player_id] = input


## Ein Simulationsschritt. Öffentlich, damit Tests den Takt selbst führen können.
func tick(delta: float) -> void:
	_ensure_world()  # auch ein Takt ohne Spieler braucht eine Welt
	_tick += 1
	_game_hours += WorldClock.to_game_hours(delta)
	for player_id: int in _players:
		var state: PlayerState = _players[player_id]
		var input: PlayerInput = _inputs[player_id]
		# Erst notieren, damit ein neues Angebot das bestätigte nicht verdrängt.
		if input.note_offer > 0:
			_offers.take_note(player_id, state, input.note_offer, _game_hours)
		if not input.interact_target.is_empty():
			_try_eat(player_id, state, input.interact_target)
		PlayerMotion.step(state, input, _world.terrain, delta, _world.obstacles)
		_offers.check_finds(state, _world.items(), _game_hours)
		_journal.refresh_nearby(player_id, state)
		_offers.expire(state, _game_hours)
		input.jump = false             # verbraucht
		input.interact_target = ""     # verbraucht
		input.note_offer = 0           # verbraucht
		_needs.update(player_id, state, delta)
		_journal.update(state, delta)
	# Kernregel: Nicht Notiertes darf sich verändern (ADR-008).
	while _game_hours >= _next_drift_at:
		_drift.drift(_world, _players.values())
		_next_drift_at += DriftSystem.DRIFT_INTERVAL_HOURS
	events.publish(EVENT_TICK, {"tick": _tick, "delta": delta})
	var world_items: Array[Dictionary] = _world.items()
	for player_id: int in _players:
		var connection: LocalConnection = _connections[player_id]
		connection.deliver(PlayerSnapshot.to_dict(_tick, player_id, _players[player_id], world_items, _game_hours))


## Prüft den Vorschlag des Clients (ADR-006) und isst, wenn alles stimmt.
func _try_eat(player_id: int, state: PlayerState, placement_id: String) -> void:
	if not _world.has_item(placement_id):
		return
	var placement: Dictionary = _world.get_item(placement_id)
	if not Interaction.in_reach(Interaction.eye_from_feet(state.position), placement["position"]):
		return
	var item: Dictionary = registry.get_entry(InkoraApi.CATEGORY_ITEMS, placement["item"])
	var satisfies: Dictionary = item.get("satisfies", {})
	if satisfies.is_empty():
		return
	for need_id: String in satisfies:
		_needs.satisfy(state, need_id, satisfies[need_id])
	_world.remove_item(placement_id)
	_offers.offer_eat(state, placement, _game_hours)
	events.publish(EVENT_ITEM_EATEN, {"player_id": player_id, "item": placement["item"], "placement": placement_id})


## Was der Client über Gegenstände wissen muss: Name, Grafik, essbar.
func _item_definitions_for_client() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in registry.ids(InkoraApi.CATEGORY_ITEMS):
		var item: Dictionary = registry.get_entry(InkoraApi.CATEGORY_ITEMS, id)
		result.append({
			"id": id,
			"name": item["name"],
			"visual": item["visual"],
			"edible": not (item["satisfies"] as Dictionary).is_empty(),
		})
	return result


## Was der Client über Pflanzenarten wissen muss: Name und Grafik.
func _plant_definitions_for_client() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in registry.ids(InkoraApi.CATEGORY_PLANTS):
		var plant: Dictionary = registry.get_entry(InkoraApi.CATEGORY_PLANTS, id)
		result.append({"id": id, "name": plant["name"], "visual": plant["visual"]})
	return result


## Kopie des wahren Zustands, nur für Tests und Werkzeuge im Server.
func get_player_state(player_id: int) -> PlayerState:
	var state: PlayerState = _players.get(player_id)
	if state == null:
		return null
	var copy := PlayerState.new()
	copy.position = state.position
	copy.velocity = state.velocity
	copy.yaw = state.yaw
	copy.on_floor = state.on_floor
	copy.needs = state.needs.duplicate()
	copy.journal = state.journal.duplicate(true)
	copy.note_offer = state.note_offer.duplicate(true)
	copy.offered_moments = state.offered_moments.duplicate()
	copy.next_offer_id = state.next_offer_id
	copy.near_entries = state.near_entries.duplicate()
	return copy
