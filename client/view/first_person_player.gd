class_name FirstPersonPlayer
extends CharacterBody3D
## Spielerfigur in First-Person.
##
## Liest ausschließlich Aktionen der Input Map (siehe project.godot).
## Einzige Ausnahme: Mausbewegung, denn die lässt sich nicht als Aktion
## abbilden. Für Gamepad und Pfeiltasten gibt es die Aktionen look_*.
##
## Hinweis: Bis der lokale Server steht (M1, Schritt 2), bewegt sich die
## Figur noch im Client. Danach schickt der Client nur noch Eingaben.

@export var walk_speed: float = 4.0         # Meter pro Sekunde
@export var sprint_speed: float = 7.0       # Meter pro Sekunde
@export var acceleration: float = 10.0      # wie schnell die Figur Tempo aufnimmt
@export var jump_velocity: float = 4.5      # Meter pro Sekunde nach oben
@export var mouse_sensitivity: float = 0.0025  # Radiant pro Pixel
@export var stick_look_speed: float = 2.5   # Radiant pro Sekunde
## Unter dieser Höhe wird die Figur zurückgesetzt (Schutz vor Durchfallen).
@export var fall_limit: float = -50.0

const PITCH_LIMIT: float = deg_to_rad(85.0)

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _spawn_position: Vector3

@onready var _head: Node3D = $Head


func _ready() -> void:
	_spawn_position = global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Setzt den Startpunkt, an den die Figur nach einem Sturz zurückkehrt.
func set_spawn(spawn: Vector3) -> void:
	_spawn_position = spawn
	global_position = spawn
	velocity = Vector3.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("capture_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event
		_look(motion.relative * mouse_sensitivity)


func _physics_process(delta: float) -> void:
	var stick: Vector2 = Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick != Vector2.ZERO:
		_look(stick * stick_look_speed * delta)

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	var move: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction: Vector3 = transform.basis * Vector3(move.x, 0.0, move.y)
	var speed: float = sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.lerp(direction * speed, minf(acceleration * delta, 1.0))
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	move_and_slide()

	if global_position.y < fall_limit:
		set_spawn(_spawn_position)


## Dreht den Körper nach links/rechts und den Kopf nach oben/unten.
func _look(amount: Vector2) -> void:
	rotate_y(-amount.x)
	_head.rotation.x = clampf(_head.rotation.x - amount.y, -PITCH_LIMIT, PITCH_LIMIT)
