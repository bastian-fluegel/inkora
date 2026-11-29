class_name NoteOffers
extends RefCounted
## Bemerkenswerte Momente, die ein Spieler notieren kann (ADR-008).
##
## Der Server bietet einen Moment an (Fund, Essen). Erst wenn der Spieler
## ihn mit der Aktion `note` bestätigt, entsteht ein Tagebucheintrag.
## Ein Angebot gilt kurz, es gibt immer nur eines, und jeder Moment wird
## pro Spieler nur einmal angeboten. Verpasst ist verpasst.

const KIND_FIND: String = "find"
const KIND_EAT: String = "eat"
const KIND_DRINK: String = "drink"
## Wie die Art des Moments im Angebot heißt, damit Fund und Essen unterscheidbar sind.
const KIND_LABELS: Dictionary = {KIND_FIND: "Gefunden", KIND_EAT: "Gegessen", KIND_DRINK: "Getrunken"}
## Ab dieser Nähe (Meter, waagerecht) gilt eine Platzierung als gefunden.
const FIND_DISTANCE: float = 4.0
## So lange gilt ein Angebot: 8 Sekunden echte Zeit, in Spielstunden.
const OFFER_HOURS: float = 8.0 / WorldClock.SECONDS_PER_GAME_HOUR

var _registry: Registry
var _journal: JournalSystem


func _init(registry: Registry, journal: JournalSystem) -> void:
	_registry = registry
	_journal = journal


## Bietet einen Fund an, wenn der Spieler nah an eine Platzierung kommt,
## deren Gegenstand einen Fundtext hat. Läuft schon ein Angebot, wartet der
## Fund, bis es vorbei ist; so geht kein Fund verloren, weil zwei auf einmal kamen.
func check_finds(state: PlayerState, placements: Array[Dictionary], now: float) -> void:
	if not state.note_offer.is_empty():
		return
	var feet := Vector2(state.position.x, state.position.z)
	for placement: Dictionary in placements:
		var position: Vector3 = placement["position"]
		if feet.distance_to(Vector2(position.x, position.z)) > FIND_DISTANCE:
			continue
		var item: Dictionary = _registry.get_entry(InkoraApi.CATEGORY_ITEMS, placement["item"])
		if item.has("journal_on_find"):
			_offer(state, KIND_FIND, placement, item, item["journal_on_find"], now)
			if not state.note_offer.is_empty():
				return


## Bietet das Essen als Moment an, wenn der Gegenstand einen Esstext hat.
## Essen ist eine bewusste Handlung und ersetzt ein laufendes Angebot.
func offer_eat(state: PlayerState, placement: Dictionary, now: float) -> void:
	var item: Dictionary = _registry.get_entry(InkoraApi.CATEGORY_ITEMS, placement["item"])
	if item.has("journal_on_eat"):
		_offer(state, KIND_EAT, placement, item, item["journal_on_eat"], now)


## Bietet das erste Trinken als Moment an (ADR-013), wenn das Wasser einen
## Tagebuchtext hat. `point` ist die Stelle am Wasser, für das Auffrischen.
func offer_drink(state: PlayerState, water: Dictionary, point: Vector3, now: float) -> void:
	if not water.has("journal_on_use"):
		return
	var moment: Dictionary = {"id": water["id"], "place": water.get("place", ""), "position": point}
	# Beschriftung nur „Getrunken · am Teich“, ohne Namen des Knopfs.
	_offer(state, KIND_DRINK, moment, {"name": ""}, water["journal_on_use"], now)


## Entfernt ein abgelaufenes Angebot.
func expire(state: PlayerState, now: float) -> void:
	if not state.note_offer.is_empty() and now > float(state.note_offer["expires_at"]):
		state.note_offer = {}


## Der Spieler notiert. Gilt nur, wenn `offer_id` das aktuelle, noch gültige
## Angebot ist. Gibt true zurück, wenn ein Eintrag entstanden ist.
func take_note(player_id: int, state: PlayerState, offer_id: int, now: float) -> bool:
	var offer: Dictionary = state.note_offer
	if offer.is_empty() or int(offer["id"]) != offer_id or now > float(offer["expires_at"]):
		return false
	_journal.write(player_id, state, offer, now)
	state.note_offer = {}
	return true


## Was der Client vom Angebot sieht: ID, Beschriftung, verbleibende Sekunden.
static func for_client(offer: Dictionary, now: float) -> Dictionary:
	if offer.is_empty():
		return {}
	var hours_left: float = maxf(float(offer["expires_at"]) - now, 0.0)
	return {
		"id": offer["id"],
		"label": offer["label"],
		"seconds_left": hours_left * WorldClock.SECONDS_PER_GAME_HOUR,
	}


func _offer(state: PlayerState, kind: String, placement: Dictionary, item: Dictionary, text: String, now: float) -> void:
	var key: String = "%s|%s" % [kind, placement["id"]]
	if state.offered_moments.has(key):
		return
	state.offered_moments[key] = true
	state.next_offer_id += 1
	var place: String = placement.get("place", "")
	var label: String = KIND_LABELS.get(kind, kind)
	if not String(item["name"]).is_empty():
		label += ": " + String(item["name"])
	if not place.is_empty():
		label += " · " + place
	state.note_offer = {
		"id": state.next_offer_id,
		"kind": kind,
		"source": placement["id"],
		"text": text,
		"place": place,
		"position": placement["position"],
		"label": label,
		"expires_at": now + OFFER_HOURS,
	}
