class_name WorldClock
extends RefCounted
## Umrechnung zwischen echter Zeit und Spielzeit.
##
## Vorerst fest: 1 Spielstunde = 60 Sekunden (ADR-005), Tag 1 beginnt um
## 08:00 (ADR-007). Wird neu entschieden, sobald es Tag und Nacht gibt.

const SECONDS_PER_GAME_HOUR: float = 60.0
## Uhrzeit beim Spielstart.
const START_HOUR: float = 8.0


static func to_game_hours(seconds: float) -> float:
	return seconds / SECONDS_PER_GAME_HOUR


## Spielstunden seit Start als Text, z. B. „Tag 1, 08:14“.
static func format(hours_since_start: float) -> String:
	var total_minutes: int = floori((START_HOUR + hours_since_start) * 60.0)
	var day: int = total_minutes / (24 * 60) + 1
	var minute_of_day: int = total_minutes % (24 * 60)
	return "Tag %d, %02d:%02d" % [day, minute_of_day / 60, minute_of_day % 60]
