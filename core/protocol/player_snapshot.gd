class_name PlayerSnapshot
extends RefCounted
## Baut aus dem Server-Zustand das Dictionary, das der Client sieht.
## Es ist immer eine Kopie: Änderungen daran erreichen den Server nie.


## `world_items`: Platzierungen aus WorldState.items() (schon Kopien).
## `now`: vergangene Spielstunden, für die Restzeit des Notier-Angebots.
## `animals`: aktive Tiere aus AnimalSystem.snapshot() (ADR-012).
static func to_dict(tick: int, player_id: int, state: PlayerState, world_items: Array[Dictionary],
		now: float, animals: Array[Dictionary] = []) -> Dictionary:
	return {
		"tick": tick,
		"player_id": player_id,
		"position": state.position,
		"velocity": state.velocity,
		"on_floor": state.on_floor,
		"needs": state.needs.duplicate(),
		"journal": state.journal.duplicate(true),
		"note_offer": NoteOffers.for_client(state.note_offer, now),
		"game_hours": now,
		"world_items": world_items.duplicate(true),
		"animals": animals.duplicate(true),
	}
