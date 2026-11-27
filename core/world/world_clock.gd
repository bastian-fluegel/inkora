class_name WorldClock
extends RefCounted
## Umrechnung zwischen echter Zeit und Spielzeit.
##
## Vorerst fest: 1 Spielstunde = 60 Sekunden (ADR-005). Wird neu entschieden,
## sobald es Tag und Nacht gibt.

const SECONDS_PER_GAME_HOUR: float = 60.0


static func to_game_hours(seconds: float) -> float:
	return seconds / SECONDS_PER_GAME_HOUR
