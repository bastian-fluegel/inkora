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
## Platzierungs-ID des Gegenstands, mit dem interagiert werden soll, sonst "".
## Nur ein Vorschlag: Der Server prüft Existenz und Reichweite (ADR-006).
var interact_target: String = ""
## ID des Notier-Angebots, das der Spieler bestätigt, sonst 0 (ADR-008).
var note_offer: int = 0

const MAX_ID_LENGTH: int = 128


func to_dict() -> Dictionary:
	return {
		"move": move,
		"yaw": yaw,
		"jump": jump,
		"sprint": sprint,
		"interact_target": interact_target,
		"note_offer": note_offer,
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
	var raw_target: Variant = data.get("interact_target", "")
	if raw_target is String and (raw_target as String).length() <= MAX_ID_LENGTH:
		input.interact_target = raw_target
	var raw_offer: Variant = data.get("note_offer", 0)
	if raw_offer is int and raw_offer > 0:
		input.note_offer = raw_offer
	return input


static func _as_bool(value: Variant) -> bool:
	return value is bool and value
