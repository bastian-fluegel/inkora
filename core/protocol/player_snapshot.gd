class_name PlayerSnapshot
extends RefCounted
## Baut aus dem Server-Zustand eines Spielers das Dictionary, das der Client
## sieht. Es ist immer eine Kopie: Änderungen daran erreichen den Server nie.


static func to_dict(tick: int, player_id: int, state: PlayerState) -> Dictionary:
	return {
		"tick": tick,
		"player_id": player_id,
		"position": state.position,
		"velocity": state.velocity,
		"on_floor": state.on_floor,
		"needs": state.needs.duplicate(),
	}
