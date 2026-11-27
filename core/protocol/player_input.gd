class_name PlayerInput
extends RefCounted
## Eingabe eines Spielers für einen Takt. Das Einzige, was der Client schickt.
##
## Wird als Dictionary übertragen. `from_dict` prüft und begrenzt alle Werte,
## denn der Server traut dem Client nicht. Unbekannte Felder werden ignoriert.

## Laufrichtung relativ zum Blick: x = rechts, y = rückwärts. Länge höchstens 1.
var move: Vector2 = Vector2.ZERO
## Gierwinkel des Blicks in Radiant (Drehung um die Hochachse).
var yaw: float = 0.0
## Springen wurde seit der letzten Eingabe angefordert.
var jump: bool = false
var sprint: bool = false


func to_dict() -> Dictionary:
	return {
		"move": move,
		"yaw": yaw,
		"jump": jump,
		"sprint": sprint,
	}


static func from_dict(data: Dictionary) -> PlayerInput:
	var input := PlayerInput.new()
	var raw_move: Variant = data.get("move", Vector2.ZERO)
	if raw_move is Vector2 and (raw_move as Vector2).is_finite():
		input.move = (raw_move as Vector2).limit_length(1.0)
	var raw_yaw: Variant = data.get("yaw", 0.0)
	if (raw_yaw is float or raw_yaw is int) and is_finite(float(raw_yaw)):
		input.yaw = wrapf(float(raw_yaw), -PI, PI)
	# Nur echte bools zählen; Text oder Zahlen gelten als „nein“.
	input.jump = _as_bool(data.get("jump", false))
	input.sprint = _as_bool(data.get("sprint", false))
	return input


static func _as_bool(value: Variant) -> bool:
	return value is bool and value
