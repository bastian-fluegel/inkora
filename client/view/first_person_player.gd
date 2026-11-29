class_name FirstPersonPlayer
extends Node3D
## Sichtbare Spielerfigur in First-Person. Reine Wahrnehmung (ADR-004).
##
## Schickt pro Physik-Tick die gesammelte Eingabe an den Server und zeigt die
## Position aus den Snapshots, weich interpoliert zwischen den letzten zweien.
## Bestimmt, welcher Gegenstand (oder ob Wasser, ADR-013) im Blick liegt, und
## meldet das der Oberfläche.
## Ändert selbst nie den Zustand der Welt.

## Der Gegenstand im Blick hat gewechselt. Leere ID = nichts im Blick.
## Beim Wasser ist die ID Interaction.WATER_TARGET und `definition` {"name", "drink": true}.
signal focus_changed(placement_id: String, definition: Dictionary)

var _connection: ServerConnection
var _input: InputCollector
var _world_items: WorldItemsView
var _previous_position: Vector3
var _current_position: Vector3
var _focus: String = ""
var _on_floor: bool = true
var _terrain: ValleyTerrain
## Wasser aus der Begrüßung; leer oder nicht trinkbar = kein Trinken anbieten.
var _water: Dictionary = {}
## ID des aktuellen Notier-Angebots aus dem letzten Snapshot, 0 = keines.
var _offer_id: int = 0

@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera


## Verbindet die Figur mit Server, Eingabe und Gegenständen.
## `welcome` kommt aus join().
func setup(connection: ServerConnection, input: InputCollector, world_items: WorldItemsView,
		welcome: Dictionary, terrain: ValleyTerrain = null) -> void:
	_connection = connection
	_terrain = terrain
	_water = welcome.get("water", {})
	_input = input
	_world_items = world_items
	_head.position.y = Interaction.EYE_HEIGHT
	# Blickrichtung aus dem Spielstand übernehmen (ADR-010).
	_input.yaw = float(welcome.get("yaw", 0.0))
	var snapshot: Dictionary = welcome["snapshot"]
	_previous_position = snapshot["position"]
	_current_position = _previous_position
	global_position = _current_position
	_connection.snapshot_received.connect(_on_snapshot_received)


func _physics_process(_delta: float) -> void:
	if _connection != null:
		_connection.send_input(_input.collect(_focus, _offer_id).to_dict())


func _process(_delta: float) -> void:
	if _input == null:
		return
	var fraction: float = Engine.get_physics_interpolation_fraction()
	global_position = _previous_position.lerp(_current_position, fraction)
	rotation.y = _input.yaw
	_head.rotation.x = _input.pitch
	_update_focus()


func _update_focus() -> void:
	var forward: Vector3 = -_camera.global_basis.z
	var focus: String = Interaction.pick_focus(_camera.global_position, forward, _world_items.focus_candidates())
	# Gegenstände gehen vor; sonst Wasser, wenn der Blick in Reichweite darauf fällt.
	if focus.is_empty() and _can_drink() \
			and Interaction.water_in_view(_terrain, _camera.global_position, forward) != null:
		focus = Interaction.WATER_TARGET
	if focus != _focus:
		_focus = focus
		if focus == Interaction.WATER_TARGET:
			focus_changed.emit(focus, {"name": _water.get("label", ""), "drink": true})
		else:
			focus_changed.emit(focus, _world_items.definition_at(focus))


## Steht die Figur laut letztem Snapshot auf dem Boden? (für Schrittgeräusche)
func is_on_floor() -> bool:
	return _on_floor


func _can_drink() -> bool:
	return _terrain != null and bool(_water.get("drinkable", false))


func _on_snapshot_received(snapshot: Dictionary) -> void:
	_previous_position = _current_position
	_current_position = snapshot["position"]
	_on_floor = bool(snapshot.get("on_floor", true))
	var offer: Dictionary = snapshot.get("note_offer", {})
	_offer_id = int(offer.get("id", 0))
