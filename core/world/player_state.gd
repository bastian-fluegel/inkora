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
## Tagebuch dieses Spielers (ADR-007), älteste Einträge zuerst.
## Jeder Eintrag: {"id", "text", "written_at", "ink", "kind", "source", "place", "position"?}.
var journal: Array[Dictionary] = []
## Aktuelles Angebot, einen Moment zu notieren (ADR-008), oder {}.
var note_offer: Dictionary = {}
## Schon angebotene Momente ("kind|platzierung" -> true), damit keiner doppelt kommt.
var offered_moments: Dictionary = {}
var next_offer_id: int = 0
## Einträge, an deren Ort der Spieler gerade steht (Eintrags-ID -> true).
## Damit zählt ein Besuch nur beim Hineingehen (ADR-008).
var near_entries: Dictionary = {}
