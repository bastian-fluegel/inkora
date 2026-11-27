class_name FirstPersonPlayer
extends Node3D
## Sichtbare Spielerfigur in First-Person. Reine Wahrnehmung (ADR-004).
##
## Schickt pro Physik-Tick die gesammelte Eingabe an den Server und zeigt die
## Position aus den Snapshots, weich interpoliert zwischen den letzten zweien.
## Ändert selbst nie den Zustand der Welt.

var _connection: ServerConnection
var _input: InputCollector
var _previous_position: Vector3
var _current_position: Vector3

@onready var _head: Node3D = $Head


## Verbindet die Figur mit Server und Eingabe. `welcome` kommt aus join().
func setup(connection: ServerConnection, input: InputCollector, welcome: Dictionary) -> void:
	_connection = connection
	_input = input
	var snapshot: Dictionary = welcome["snapshot"]
	_previous_position = snapshot["position"]
	_current_position = _previous_position
	global_position = _current_position
	_connection.snapshot_received.connect(_on_snapshot_received)


func _physics_process(_delta: float) -> void:
	if _connection != null:
		_connection.send_input(_input.collect().to_dict())


func _process(_delta: float) -> void:
	if _input == null:
		return
	var fraction: float = Engine.get_physics_interpolation_fraction()
	global_position = _previous_position.lerp(_current_position, fraction)
	rotation.y = _input.yaw
	_head.rotation.x = _input.pitch


func _on_snapshot_received(snapshot: Dictionary) -> void:
	_previous_position = _current_position
	_current_position = snapshot["position"]
