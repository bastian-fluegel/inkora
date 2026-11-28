class_name JournalSystem
extends RefCounted
## Tagebuch eines Spielers: Einträge schreiben und verblassen lassen
## (ADR-007, ADR-008).
##
## Das Tagebuch liegt im PlayerState, gehört also genau einem Spieler
## (Regel 6). Die Texte kommen aus den Packs, der Kern kennt keinen Spieltext.
## Ein einmal geschriebener Eintrag ändert seinen Text nie; nur die Tinte
## verblasst.

## Ein Eintrag wurde geschrieben.
## Nutzdaten: {"player_id": int, "entry_id": int, "kind": String, "source": String}.
const EVENT_ENTRY_WRITTEN: StringName = &"core:journal_entry_written"

## In so vielen Spielstunden verblasst frische Tinte vollständig.
const FADE_HOURS: float = 48.0
## Höchstlänge eines Eintrags in Zeichen.
const MAX_TEXT_LENGTH: int = 500

var _events: EventBus


func _init(events: EventBus) -> void:
	_events = events


## Schreibt einen frischen Eintrag ins Tagebuch des Spielers.
## `moment` enthält "text" und optional "kind", "source", "place", "position".
func write(player_id: int, state: PlayerState, moment: Dictionary, written_at: float) -> int:
	var entry_id: int = 1
	if not state.journal.is_empty():
		entry_id = int(state.journal[-1]["id"]) + 1
	var entry: Dictionary = {
		"id": entry_id,
		"text": String(moment.get("text", "")).left(MAX_TEXT_LENGTH),
		"written_at": written_at,
		"ink": 1.0,
		"kind": moment.get("kind", ""),
		"source": moment.get("source", ""),
		"place": moment.get("place", ""),
	}
	if moment.has("position"):
		entry["position"] = moment["position"]
	state.journal.append(entry)
	_events.publish(EVENT_ENTRY_WRITTEN, {
		"player_id": player_id, "entry_id": entry_id, "kind": entry["kind"], "source": entry["source"],
	})
	return entry_id


## Lässt die Tinte aller Einträge um `seconds` echte Zeit verblassen.
func update(state: PlayerState, seconds: float) -> void:
	var fade: float = WorldClock.to_game_hours(seconds) / FADE_HOURS
	for entry: Dictionary in state.journal:
		entry["ink"] = maxf(float(entry["ink"]) - fade, 0.0)
