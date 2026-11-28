class_name InputCollector
extends Node
## Sammelt die Eingaben des Spielers aus den Aktionen der Input Map.
##
## Der Blick (yaw, pitch) wird hier sofort aktualisiert, damit sich die Kamera
## ohne Verzögerung dreht. Der Server bekommt den Gierwinkel als Eingabe.
## Ausnahme von Regel 8: Mausbewegung lässt sich nicht als Aktion abbilden.

@export var mouse_sensitivity: float = 0.0025  # Radiant pro Pixel
@export var stick_look_speed: float = 2.5      # Radiant pro Sekunde

const PITCH_LIMIT: float = deg_to_rad(85.0)

## Gierwinkel: Drehung um die Hochachse, in Radiant.
var yaw: float = 0.0
## Neigung des Kopfes, in Radiant. Bleibt im Client, der Server braucht sie nicht.
var pitch: float = 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Läuft nicht, solange das Spiel pausiert ist (Pausenmenü): Ein Klick ins
## Menü fängt die Maus dann nicht ein. Esc (Aktion `menu`) öffnet das Menü,
## das gibt die Maus frei.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("capture_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event
		_look(motion.relative * mouse_sensitivity)


func _process(delta: float) -> void:
	var stick: Vector2 = Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick != Vector2.ZERO:
		_look(stick * stick_look_speed * delta)


## Baut die Eingabe für den nächsten Server-Takt. Im Physik-Tick aufrufen:
## Dann zählt ein Tastendruck für Springen und Interagieren genau einmal.
## `focused_target` ist die Platzierung im Blick ("" = nichts),
## `offer_id` das aktuelle Notier-Angebot aus dem Snapshot (0 = keines).
func collect(focused_target: String = "", offer_id: int = 0) -> PlayerInput:
	var input := PlayerInput.new()
	input.move = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	input.yaw = yaw
	input.sprint = Input.is_action_pressed("sprint")
	input.jump = Input.is_action_just_pressed("jump")
	if Input.is_action_just_pressed("interact"):
		input.interact_target = focused_target
	if Input.is_action_just_pressed("note"):
		input.note_offer = offer_id
	return input


func _look(amount: Vector2) -> void:
	yaw = wrapf(yaw - amount.x, -PI, PI)
	pitch = clampf(pitch - amount.y, -PITCH_LIMIT, PITCH_LIMIT)
