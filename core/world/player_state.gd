class_name PlayerState
extends RefCounted
## Wahrer Zustand eines Spielers. Lebt nur im Server.

## Position der Füße in Metern.
var position: Vector3 = Vector3.ZERO
## Geschwindigkeit in Metern pro Sekunde.
var velocity: Vector3 = Vector3.ZERO
## Gierwinkel aus der letzten Eingabe, bestimmt die Laufrichtung.
var yaw: float = 0.0
var on_floor: bool = false
## Bedürfnisse: ID (pack:name) -> aktueller Wert.
var needs: Dictionary = {}
