class_name Interaction
extends RefCounted
## Regeln für die Interaktion mit Gegenständen in der Welt (ADR-006).
##
## Der Client nutzt `pick_focus`, um zu zeigen, was im Blick liegt. Der Server
## nutzt `in_reach`, um zu prüfen, ob die Interaktion erlaubt ist.

## Augenhöhe über den Füßen in Metern.
const EYE_HEIGHT: float = 1.6
## So weit reicht der Arm, gemessen vom Auge.
const REACH: float = 2.5
## Spielraum des Servers, weil der Client interpoliert und leicht hinterherhängt.
const SERVER_TOLERANCE: float = 0.5
## So weit darf ein Gegenstand neben der Blicklinie liegen und trotzdem gelten.
const FOCUS_RADIUS: float = 0.35


## Auge eines Spielers, dessen Füße bei `feet` stehen.
static func eye_from_feet(feet: Vector3) -> Vector3:
	return feet + Vector3(0.0, EYE_HEIGHT, 0.0)


## Server-Prüfung: Ist `target` vom Auge aus erreichbar?
static func in_reach(eye: Vector3, target: Vector3) -> bool:
	return eye.distance_to(target) <= REACH + SERVER_TOLERANCE


## Welcher Gegenstand liegt im Blick? `candidates` sind Dictionaries mit
## "id" und "position". Gibt die ID des nächsten zurück oder "".
static func pick_focus(eye: Vector3, forward: Vector3, candidates: Array) -> String:
	var direction: Vector3 = forward.normalized()
	var best_id: String = ""
	var best_distance: float = INF
	for candidate: Dictionary in candidates:
		var offset: Vector3 = (candidate["position"] as Vector3) - eye
		var along: float = offset.dot(direction)
		if along <= 0.0 or along > REACH:
			continue
		var beside: float = (offset - direction * along).length()
		if beside <= FOCUS_RADIUS and along < best_distance:
			best_distance = along
			best_id = candidate["id"]
	return best_id
