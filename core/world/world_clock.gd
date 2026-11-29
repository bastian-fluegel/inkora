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


## Uhr fürs HUD wie in Tuschtal: „Tag 1 · 08:10 · Morgen“ (Minuten in
## Zehnerschritten abgerundet).
static func format_hud(hours_since_start: float) -> String:
	var total_minutes: int = floori((START_HOUR + hours_since_start) * 60.0)
	var day: int = total_minutes / (24 * 60) + 1
	var minute_of_day: int = total_minutes % (24 * 60)
	var hour: int = minute_of_day / 60
	var minute: int = (minute_of_day % 60) / 10 * 10
	return "Tag %d · %02d:%02d · %s" % [day, hour, minute, part_of_day(hour)]


static func part_of_day(hour: int) -> String:
	if hour < 5 or hour >= 21:
		return "Nacht"
	if hour < 10:
		return "Morgen"
	if hour < 17:
		return "Tag"
	return "Abend"


## Stunde des Tages (0 bis unter 24) zu den Spielstunden seit Start.
static func hour_of_day(hours_since_start: float) -> float:
	return fposmod(START_HOUR + hours_since_start, 24.0)
