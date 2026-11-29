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
## Ziel einer Interaktion mit dem Wasser statt mit einer Platzierung (ADR-013).
const WATER_TARGET: String = "core:water"
## Bis zum Wasser reicht der Blick etwas weiter, weil der Spiegel unter dem Ufer liegt.
const WATER_REACH: float = 3.0
## Abstand der Proben auf der Suche nach Wasser vor der Figur.
const WATER_STEP: float = 0.25


## Auge eines Spielers, dessen Füße bei `feet` stehen.
static func eye_from_feet(feet: Vector3) -> Vector3:
	return feet + Vector3(0.0, EYE_HEIGHT, 0.0)


## Server-Prüfung: Ist `target` vom Auge aus erreichbar?
static func in_reach(eye: Vector3, target: Vector3) -> bool:
	return eye.distance_to(target) <= REACH + SERVER_TOLERANCE


## Server-Prüfung: Liegt vor der Figur (Füße `feet`, Blick `yaw`) Wasser?
## Sucht waagerecht in Blickrichtung bis `reach` Meter, ab den Füßen.
## Gibt den ersten nassen Punkt auf dem Wasserspiegel zurück oder null.
static func water_ahead(terrain: ValleyTerrain, feet: Vector3, yaw: float,
		reach: float = WATER_REACH + SERVER_TOLERANCE) -> Variant:
	# Blickrichtung wie in PlayerMotion: yaw 0 schaut nach -z.
	var forward := Vector2(-sin(yaw), -cos(yaw))
	var distance: float = 0.0
	while distance <= reach:
		var x: float = feet.x + forward.x * distance
		var z: float = feet.z + forward.y * distance
		if terrain.water_depth(x, z) > 0.0:
			return Vector3(x, terrain.water_level(), z)
		distance += WATER_STEP
	return null


## Client: Trifft der Blick (Auge `eye`, Richtung `forward`) in Reichweite
## auf den Wasserspiegel? Gibt den Punkt zurück oder null.
static func water_in_view(terrain: ValleyTerrain, eye: Vector3, forward: Vector3) -> Variant:
	var direction: Vector3 = forward.normalized()
	var drop: float = eye.y - terrain.water_level()
	if direction.y >= -0.01 or drop <= 0.0:
		return null  # Blick geht nicht nach unten oder das Auge ist unter Wasser
	var along: float = drop / -direction.y
	if along > WATER_REACH:
		return null
	var hit: Vector3 = eye + direction * along
	if terrain.water_depth(hit.x, hit.z) <= 0.0:
		return null  # dort ist Ufer, das Gelände liegt über dem Spiegel
	return hit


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
