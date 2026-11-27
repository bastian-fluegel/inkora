class_name LocalServer
extends Node
## Eingebauter Server: hält die Wahrheit und führt den Takt (ADR-004).
##
## Läuft im selben Prozess wie der Client, auch im Einzelspieler. Beim ersten
## Spieler lädt er die Packs. Pro Physik-Tick (60 Hz) wendet er die zuletzt
## erhaltenen Eingaben an, lässt die Bedürfnisse sinken, veröffentlicht
## `core:tick` auf dem Ereignis-Bus und schickt jedem Spieler einen Snapshot.

## Ereignis pro Takt. Nutzdaten: {"tick": int, "delta": float}.
const EVENT_TICK: StringName = &"core:tick"
## Ein Spieler ist beigetreten. Nutzdaten: {"player_id": int}.
const EVENT_PLAYER_JOINED: StringName = &"core:player_joined"

## Startpunkt neuer Spieler (x, z); die Höhe ergibt sich aus dem Gelände.
const SPAWN_XZ: Vector2 = Vector2(0.0, 40.0)

## Seed der Welt. Später aus dem gespeicherten Weltzustand (core/world).
var world_seed: int = 1
## Ordner, aus dem die Packs geladen werden.
var packs_root: String = "res://packs/"
var events: EventBus = EventBus.new()
var registry: Registry = Registry.new()
## Bericht des letzten Pack-Ladens (geladene Packs, Fehler, Hinweise).
var load_report: PackLoader.Report

var _terrain: ValleyTerrain
var _needs: NeedSystem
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


## Meldet einen Spieler an und gibt die Begrüßung für den Client zurück.
func add_player(connection: LocalConnection) -> Dictionary:
	_ensure_world()
	var player_id: int = _next_player_id
	_next_player_id += 1

	var state := PlayerState.new()
	var ground: float = _terrain.height_at(SPAWN_XZ.x, SPAWN_XZ.y)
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
		"snapshot": PlayerSnapshot.to_dict(_tick, player_id, state),
	}


## Lädt beim ersten Bedarf Packs und Gelände.
func _ensure_world() -> void:
	if _terrain != null:
		return
	load_report = PackLoader.load_packs(packs_root, registry)
	for note: String in load_report.notes:
		print(note)
	for error: String in load_report.errors:
		push_warning(error)
	_needs = NeedSystem.new(registry, events)
	_terrain = ValleyTerrain.new(world_seed)


## Nimmt eine Eingabe entgegen. Wirkt erst beim nächsten Takt.
func receive_input(player_id: int, data: Dictionary) -> void:
	if not _players.has(player_id):
		return
	var input: PlayerInput = PlayerInput.from_dict(data)
	# Sprung-Wünsche gehen nicht verloren, wenn zwei Eingaben vor einem Takt kommen.
	var previous: PlayerInput = _inputs[player_id]
	input.jump = input.jump or previous.jump
	_inputs[player_id] = input


## Ein Simulationsschritt. Öffentlich, damit Tests den Takt selbst führen können.
func tick(delta: float) -> void:
	_tick += 1
	for player_id: int in _players:
		var input: PlayerInput = _inputs[player_id]
		PlayerMotion.step(_players[player_id], input, _terrain, delta)
		input.jump = false  # verbraucht
		_needs.update(player_id, _players[player_id], delta)
	events.publish(EVENT_TICK, {"tick": _tick, "delta": delta})
	for player_id: int in _players:
		var connection: LocalConnection = _connections[player_id]
		connection.deliver(PlayerSnapshot.to_dict(_tick, player_id, _players[player_id]))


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
	return copy
