class_name FirstPersonPlayer
extends Node3D
## Sichtbare Spielerfigur in First-Person. Reine Wahrnehmung (ADR-004).
##
## Schickt pro Physik-Tick die gesammelte Eingabe an den Server und zeigt die
## Position aus den Snapshots, weich interpoliert zwischen den letzten zweien.
## Bestimmt, welcher Gegenstand im Blick liegt, und meldet das der Oberfläche.
## Ändert selbst nie den Zustand der Welt.

## Der Gegenstand im Blick hat gewechselt. Leere ID = nichts im Blick.
signal focus_changed(placement_id: String, definition: Dictionary)

var _connection: ServerConnection
var _input: InputCollector
var _world_items: WorldItemsView
var _previous_position: Vector3
var _current_position: Vector3
var _focus: String = ""
## ID des aktuellen Notier-Angebots aus dem letzten Snapshot, 0 = keines.
var _offer_id: int = 0

@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera


## Verbindet die Figur mit Server, Eingabe und Gegenständen.
## `welcome` kommt aus join().
func setup(connection: ServerConnection, input: InputCollector, world_items: WorldItemsView,
		welcome: Dictionary) -> void:
	_connection = connection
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
	if focus != _focus:
		_focus = focus
		focus_changed.emit(focus, _world_items.definition_at(focus))


func _on_snapshot_received(snapshot: Dictionary) -> void:
	_previous_position = _current_position
	_current_position = snapshot["position"]
	var offer: Dictionary = snapshot.get("note_offer", {})
	_offer_id = int(offer.get("id", 0))
