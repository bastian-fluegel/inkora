class_name LocalServer
extends Node
## Eingebauter Server: hält die Wahrheit und führt den Takt (ADR-004).
##
## Läuft im selben Prozess wie der Client, auch im Einzelspieler. Beim ersten
## Spieler lädt er die Packs und legt die Gegenstände in die Welt. Pro
## Physik-Tick (60 Hz) wendet er die zuletzt erhaltenen Eingaben an (Bewegung,
## Essen, Trinken, Notieren), bietet bemerkenswerte Momente zum Notieren an, lässt
## Bedürfnisse sinken und Tinte verblassen, veröffentlicht `core:tick` auf dem
## Ereignis-Bus und schickt jedem Spieler einen Snapshot.

## Ereignis pro Takt. Nutzdaten: {"tick": int, "delta": float}.
const EVENT_TICK: StringName = &"core:tick"
## Ein Spieler ist beigetreten. Nutzdaten: {"player_id": int}.
const EVENT_PLAYER_JOINED: StringName = &"core:player_joined"
## Ein Spieler hat etwas gegessen.
## Nutzdaten: {"player_id": int, "item": String, "placement": String}.
const EVENT_ITEM_EATEN: StringName = &"core:item_eaten"
## Ein Spieler hat am Wasser getrunken (ADR-013).
## Nutzdaten: {"player_id": int, "water": String, "position": Vector3}.
const EVENT_WATER_USED: StringName = &"core:water_used"

## Startpunkt neuer Spieler (x, z); die Höhe ergibt sich aus dem Gelände.
const SPAWN_XZ: Vector2 = Vector2(0.0, 40.0)
## Um den Startplatz und um Platzierungen wächst nichts (ADR-009).
const SPAWN_CLEAR: float = 6.0
const ITEM_CLEAR: float = 2.5
## Automatisch speichern nach so vielen Sekunden Spielzeit (ADR-010).
const AUTOSAVE_SECONDS: float = 120.0

## Seed der Welt; kommt aus dem Spielstand, wenn es einen gibt.
var world_seed: int = 1
## Pfad des Spielstands (ADR-010). Leer = nicht speichern (z. B. in Tests).
var save_path: String = ""
## Meldung für den Client nach dem Laden (z. B. Spielstand beschädigt), sonst "".
var load_notice: String = ""
## Ordner, aus dem die Packs geladen werden.
var packs_root: String = "res://packs/"
var events: EventBus = EventBus.new()
var registry: Registry = Registry.new()
## Bericht des letzten Pack-Ladens (geladene Packs, Fehler, Hinweise).
var load_report: PackLoader.Report

var _world: WorldState
var _needs: NeedSystem
var _journal: JournalSystem
var _offers: NoteOffers
var _drift: DriftSystem
var _animals: AnimalSystem
## Spielstunde, zu der die Welt das nächste Mal driften darf.
var _next_drift_at: float = DriftSystem.DRIFT_INTERVAL_HOURS
## Vergangene Spielstunden seit Serverstart.
var _game_hours: float = 0.0
var _tick: int = 0
var _next_player_id: int = 1
var _players: Dictionary = {}       # player_id -> PlayerState
var _inputs: Dictionary = {}        # player_id -> PlayerInput (zuletzt erhalten)
var _connections: Dictionary = {}   # player_id -> LocalConnection
## Gespeichertes Profil für den ersten Spieler, bis er beitritt.
var _saved_profile: Dictionary = {}
var _since_save: float = 0.0
## Nach „Neues Spiel“ nichts mehr schreiben, bis die Szene neu startet.
var _saving_disabled: bool = false
## Wurde ein Spielstand geladen? (für „Weiterspielen“ auf dem Titel)
var _resumed: bool = false


func _init() -> void:
	# Erst nach den Eingaben des Clients im selben Physik-Tick rechnen.
	process_physics_priority = 100


func _physics_process(delta: float) -> void:
	tick(delta)


## Aktueller Takt seit Serverstart.
func current_tick() -> int:
	return _tick


## Vergangene Spielstunden seit Serverstart.
func game_hours() -> float:
	return _game_hours


## Meldet einen Spieler an und gibt die Begrüßung für den Client zurück.
func add_player(connection: LocalConnection) -> Dictionary:
	_ensure_world()
	var player_id: int = _next_player_id
	_next_player_id += 1

	var state := PlayerState.new()
	var ground: float = _world.terrain.height_at(SPAWN_XZ.x, SPAWN_XZ.y)
	state.position = Vector3(SPAWN_XZ.x, ground, SPAWN_XZ.y)
	state.on_floor = true
	state.needs = _needs.initial_needs()
	if player_id == 1 and not _saved_profile.is_empty():
		_apply_profile(state, _saved_profile)
		_saved_profile = {}
	_players[player_id] = state
	_inputs[player_id] = PlayerInput.new()
	_connections[player_id] = connection

	events.publish(EVENT_PLAYER_JOINED, {"player_id": player_id})
	return {
		"player_id": player_id,
		"world_seed": world_seed,
		"notice": load_notice,
		"resumed": _resumed,
		"yaw": state.yaw,
		"needs": _needs.definitions_for_client(),
		"items": _item_definitions_for_client(),
		"plant_types": _plant_definitions_for_client(),
		"plants": _world.plants(),
		"animal_types": _animal_definitions_for_client(),
		"water": _water_for_client(),
		"sounds": _sounds_for_client(),
		"snapshot": PlayerSnapshot.to_dict(_tick, player_id, state, _world.items(), _game_hours, _animals.snapshot()),
	}


## Lädt beim ersten Bedarf Packs, Gelände und Gegenstände.
func _ensure_world() -> void:
	if _world != null:
		return
	load_report = PackLoader.load_packs(packs_root, registry)
	for note: String in load_report.notes:
		print(note)
	for error: String in load_report.errors:
		push_warning(error)
	_needs = NeedSystem.new(registry, events)
	_journal = JournalSystem.new(events)
	_offers = NoteOffers.new(registry, _journal)
	_drift = DriftSystem.new(events)
	var saved: Dictionary = _read_save()
	if saved.get("world") is Dictionary:
		world_seed = int(SaveGame.number((saved["world"] as Dictionary).get("world_seed"), world_seed))
	_world = WorldState.new(world_seed)
	_world.place_items(registry)
	_world.place_plants(registry, SPAWN_XZ, SPAWN_CLEAR, ITEM_CLEAR)
	_animals = AnimalSystem.new(registry)
	_animals.spawn(_world)
	if not saved.is_empty():
		_restore(saved)
		_resumed = true


## Nimmt eine Eingabe entgegen. Wirkt erst beim nächsten Takt.
func receive_input(player_id: int, data: Dictionary) -> void:
	if not _players.has(player_id):
		return
	var input: PlayerInput = PlayerInput.from_dict(data)
	# Einmalige Wünsche gehen nicht verloren, wenn zwei Eingaben vor einem Takt kommen.
	var previous: PlayerInput = _inputs[player_id]
	input.jump = input.jump or previous.jump
	if input.interact_target.is_empty():
		input.interact_target = previous.interact_target
	if input.note_offer == 0:
		input.note_offer = previous.note_offer
	_inputs[player_id] = input


## Ein Simulationsschritt. Öffentlich, damit Tests den Takt selbst führen können.
func tick(delta: float) -> void:
	_ensure_world()  # auch ein Takt ohne Spieler braucht eine Welt
	_tick += 1
	_game_hours += WorldClock.to_game_hours(delta)
	for player_id: int in _players:
		var state: PlayerState = _players[player_id]
		var input: PlayerInput = _inputs[player_id]
		# Erst notieren, damit ein neues Angebot das bestätigte nicht verdrängt.
		if input.note_offer > 0:
			_offers.take_note(player_id, state, input.note_offer, _game_hours)
		if input.interact_target == Interaction.WATER_TARGET:
			_try_drink(player_id, state)
		elif not input.interact_target.is_empty():
			_try_eat(player_id, state, input.interact_target)
		PlayerMotion.step(state, input, _world.terrain, delta, _world.obstacles)
		_offers.check_finds(state, _world.items(), _game_hours)
		_journal.refresh_nearby(player_id, state)
		_offers.expire(state, _game_hours)
		input.jump = false             # verbraucht
		input.interact_target = ""     # verbraucht
		input.note_offer = 0           # verbraucht
		_needs.update(player_id, state, delta)
		_journal.update(state, delta)
	# Tiere (ADR-012): wandern, grasen, fliehen vor Spielern.
	_animals.update(_world, _players.values(), delta, WorldClock.hour_of_day(_game_hours))
	# Kernregel: Nicht Notiertes darf sich verändern (ADR-008).
	while _game_hours >= _next_drift_at:
		_drift.drift(_world, _players.values())
		_next_drift_at += DriftSystem.DRIFT_INTERVAL_HOURS
	# Automatisch speichern (ADR-010); im Pausenmenü steht der Takt, also auch das.
	_since_save += delta
	if _since_save >= AUTOSAVE_SECONDS and not save_path.is_empty():
		save_game()
	events.publish(EVENT_TICK, {"tick": _tick, "delta": delta})
	var world_items: Array[Dictionary] = _world.items()
	var animals: Array[Dictionary] = _animals.snapshot()
	for player_id: int in _players:
		var connection: LocalConnection = _connections[player_id]
		connection.deliver(PlayerSnapshot.to_dict(_tick, player_id, _players[player_id], world_items, _game_hours, animals))


## Prüft den Vorschlag des Clients (ADR-006) und isst, wenn alles stimmt.
func _try_eat(player_id: int, state: PlayerState, placement_id: String) -> void:
	if not _world.has_item(placement_id):
		return
	var placement: Dictionary = _world.get_item(placement_id)
	if not Interaction.in_reach(Interaction.eye_from_feet(state.position), placement["position"]):
		return
	var item: Dictionary = registry.get_entry(InkoraApi.CATEGORY_ITEMS, placement["item"])
	var satisfies: Dictionary = item.get("satisfies", {})
	if satisfies.is_empty():
		return
	for need_id: String in satisfies:
		_needs.satisfy(state, need_id, satisfies[need_id])
	_world.remove_item(placement_id)
	_offers.offer_eat(state, placement, _game_hours)
	events.publish(EVENT_ITEM_EATEN, {"player_id": player_id, "item": placement["item"], "placement": placement_id})


## Trinken (ADR-013): Der Server prüft selbst, ob vor der Figur Wasser ist.
## Jede Wasser-Definition aus den Packs wirkt; der erste Tagebuchtext wird angeboten.
func _try_drink(player_id: int, state: PlayerState) -> void:
	var ids: PackedStringArray = registry.ids(InkoraApi.CATEGORY_WATER)
	if ids.is_empty():
		return
	var spot: Variant = Interaction.water_ahead(_world.terrain, state.position, state.yaw)
	if spot == null:
		return
	var point: Vector3 = spot
	var offered: bool = false
	for id: String in ids:
		var water: Dictionary = registry.get_entry(InkoraApi.CATEGORY_WATER, id)
		var satisfies: Dictionary = water["satisfies"]
		for need_id: String in satisfies:
			_needs.satisfy(state, need_id, satisfies[need_id])
		if not offered and water.has("journal_on_use"):
			_offers.offer_drink(state, water, point, _game_hours)
			offered = true
		events.publish(EVENT_WATER_USED, {"player_id": player_id, "water": id, "position": point})


## Was der Client über das Wasser wissen muss: Wasserspiegel und Beschriftung.
## Ohne Wasser-Definition im Pack gibt es den Teich, aber nichts zu trinken.
func _water_for_client() -> Dictionary:
	var ids: PackedStringArray = registry.ids(InkoraApi.CATEGORY_WATER)
	var label: String = ""
	if not ids.is_empty():
		label = registry.get_entry(InkoraApi.CATEGORY_WATER, ids[0])["name"]
	return {"level": _world.terrain.water_level(), "drinkable": not ids.is_empty(), "label": label}


## Klänge aus den Packs (ADR-014): Rolle, Datei, Tageszeit, Lautstärke.
func _sounds_for_client() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in registry.ids(InkoraApi.CATEGORY_SOUNDS):
		result.append((registry.get_entry(InkoraApi.CATEGORY_SOUNDS, id) as Dictionary).duplicate())
	return result


## Was der Client über Gegenstände wissen muss: Name, Grafik, essbar.
func _item_definitions_for_client() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in registry.ids(InkoraApi.CATEGORY_ITEMS):
		var item: Dictionary = registry.get_entry(InkoraApi.CATEGORY_ITEMS, id)
		result.append({
			"id": id,
			"name": item["name"],
			"visual": item["visual"],
			"edible": not (item["satisfies"] as Dictionary).is_empty(),
		})
	return result


## Was der Client über Tierarten wissen muss: Name, Grafik, Bewegungsart.
func _animal_definitions_for_client() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in registry.ids(InkoraApi.CATEGORY_ANIMALS):
		var animal: Dictionary = registry.get_entry(InkoraApi.CATEGORY_ANIMALS, id)
		result.append({"id": id, "name": animal["name"], "visual": animal["visual"], "movement": animal["movement"],
			"calls": animal.get("call", PackedStringArray()), "call_every": animal.get("call_every", 10.0)})
	return result


## Tiere für Tests und Werkzeuge im Server (Kopien).
func animals() -> Array[Dictionary]:
	return _animals.all()


## Was der Client über Pflanzenarten wissen muss: Name und Grafik.
func _plant_definitions_for_client() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in registry.ids(InkoraApi.CATEGORY_PLANTS):
		var plant: Dictionary = registry.get_entry(InkoraApi.CATEGORY_PLANTS, id)
		result.append({"id": id, "name": plant["name"], "visual": plant["visual"]})
	return result


## Kopie des wahren Zustands, nur für Tests und Werkzeuge im Server.
func get_player_state(player_id: int) -> PlayerState:
	var state: PlayerState = _players.get(player_id)
	if state == null:
		return null
	var copy := PlayerState.new()
	copy.position = state.position
	copy.velocity = state.velocity
	copy.yaw = state.yaw
	copy.on_floor = state.on_floor
	copy.needs = state.needs.duplicate()
	copy.journal = state.journal.duplicate(true)
	copy.note_offer = state.note_offer.duplicate(true)
	copy.offered_moments = state.offered_moments.duplicate()
	copy.next_offer_id = state.next_offer_id
	copy.near_entries = state.near_entries.duplicate()
	return copy


# --- Spielstand (ADR-010) ---------------------------------------------------

## Speichert Welt und Spieler nach save_path. Gibt OK oder einen Fehlercode zurück.
func save_game() -> Error:
	_since_save = 0.0
	if save_path.is_empty() or _saving_disabled or _world == null:
		return ERR_UNCONFIGURED
	var profile: Dictionary = _saved_profile
	if _players.has(1):
		profile = _profile_of(_players[1])
	var data: Dictionary = {
		"format_version": SaveGame.FORMAT_VERSION,
		"api_version": InkoraApi.VERSION,
		"packs": Array(load_report.loaded),
		"saved_at": Time.get_datetime_string_from_system(),
		"world": _world.to_save(),
		"game_hours": _game_hours,
		"next_drift_at": _next_drift_at,
		"players": {SaveGame.LOCAL_PROFILE: profile},
	}
	var result: Error = SaveGame.write_atomic(save_path, data)
	if result != OK:
		push_warning("Speichern fehlgeschlagen (%s)" % error_string(result))
	return result


## Legt den Spielstand beiseite (nie löschen) und schreibt bis zum Neustart
## der Szene nichts mehr. Gibt den neuen Pfad des alten Stands zurück.
func start_new_game() -> String:
	_saving_disabled = true
	if save_path.is_empty():
		return ""
	return SaveGame.set_aside(save_path, "old")


func _read_save() -> Dictionary:
	if save_path.is_empty():
		return {}
	var result: Dictionary = SaveGame.read(save_path)
	match result["status"]:
		"ok":
			return result["data"]
		"broken", "too_new":
			var aside: String = SaveGame.set_aside(save_path, "broken")
			load_notice = "%s Er wurde beiseitegelegt (%s), es beginnt ein neues Spiel." % [
				result["message"], aside.get_file()]
			push_warning(load_notice)
	return {}


func _restore(saved: Dictionary) -> void:
	var world: Variant = saved.get("world", {})
	if world is Dictionary:
		for note: String in _world.apply_save(world):
			print(note)
	_game_hours = maxf(SaveGame.number(saved.get("game_hours"), 0.0), 0.0)
	var default_next: float = _game_hours + DriftSystem.DRIFT_INTERVAL_HOURS
	_next_drift_at = maxf(SaveGame.number(saved.get("next_drift_at"), default_next), _game_hours)
	var players: Variant = saved.get("players", {})
	if players is Dictionary and (players as Dictionary).get(SaveGame.LOCAL_PROFILE) is Dictionary:
		_saved_profile = players[SaveGame.LOCAL_PROFILE]


## Was von einem Spieler gespeichert wird. Das laufende Notier-Angebot und die
## Geschwindigkeit sind flüchtig und bleiben draußen.
func _profile_of(state: PlayerState) -> Dictionary:
	var journal: Array = []
	for entry: Dictionary in state.journal:
		var saved_entry: Dictionary = entry.duplicate()
		if entry.has("position"):
			saved_entry["position"] = SaveGame.vec3_to_list(entry["position"])
		journal.append(saved_entry)
	return {
		"position": SaveGame.vec3_to_list(state.position),
		"yaw": state.yaw,
		"needs": state.needs.duplicate(),
		"journal": journal,
		"offered_moments": state.offered_moments.keys(),
		"next_offer_id": state.next_offer_id,
	}


## Übernimmt ein gespeichertes Profil. Jeder Wert wird geprüft; Unbekanntes
## (z. B. Bedürfnisse, die es im Pack nicht mehr gibt) fällt weg.
func _apply_profile(state: PlayerState, profile: Dictionary) -> void:
	var limit: float = ValleyTerrain.SIZE * 0.5 - PlayerMotion.EDGE_MARGIN
	var position: Vector3 = SaveGame.list_to_vec3(profile.get("position"), state.position)
	if absf(position.x) <= limit and absf(position.z) <= limit:
		var pushed: Dictionary = _world.obstacles.push_out(Vector2(position.x, position.z), PlayerMotion.PLAYER_RADIUS)
		var spot: Vector2 = pushed["point"]
		state.position = Vector3(spot.x, _world.terrain.height_at(spot.x, spot.y), spot.y)
	state.yaw = wrapf(SaveGame.number(profile.get("yaw"), 0.0), -PI, PI)
	var needs: Variant = profile.get("needs", {})
	if needs is Dictionary:
		for id: String in state.needs:
			if (needs as Dictionary).has(id):
				var maximum: float = registry.get_entry(InkoraApi.CATEGORY_NEEDS, id)["max"]
				state.needs[id] = clampf(SaveGame.number(needs[id], state.needs[id]), 0.0, maximum)
	state.journal.clear()
	var journal: Variant = profile.get("journal", [])
	if journal is Array:
		for raw: Variant in journal:
			var entry: Variant = _entry_from_save(raw)
			if entry != null:
				state.journal.append(entry)
	var moments: Variant = profile.get("offered_moments", [])
	if moments is Array:
		for key: Variant in moments:
			if key is String:
				state.offered_moments[key] = true
	state.next_offer_id = maxi(int(SaveGame.number(profile.get("next_offer_id"), 0.0)), 0)
	# Wer beim Laden schon an einem Eintragsort steht, hat ihn nicht neu besucht.
	var feet := Vector2(state.position.x, state.position.z)
	for entry: Dictionary in state.journal:
		if entry.has("position"):
			var place: Vector3 = entry["position"]
			if feet.distance_to(Vector2(place.x, place.z)) <= JournalSystem.REFRESH_DISTANCE:
				state.near_entries[entry["id"]] = true


## Ein Tagebucheintrag aus dem Spielstand, geprüft; null, wenn er unbrauchbar ist.
func _entry_from_save(raw: Variant) -> Variant:
	if not raw is Dictionary:
		return null
	var data: Dictionary = raw
	if not data.get("text") is String:
		return null
	var entry: Dictionary = {
		"id": int(SaveGame.number(data.get("id"), 0.0)),
		"text": String(data["text"]).left(JournalSystem.MAX_TEXT_LENGTH),
		"written_at": SaveGame.number(data.get("written_at"), 0.0),
		"ink": clampf(SaveGame.number(data.get("ink"), 0.0), 0.0, 1.0),
		"kind": _text_or_empty(data.get("kind")),
		"source": _text_or_empty(data.get("source")),
		"place": _text_or_empty(data.get("place")),
	}
	if data.has("position"):
		entry["position"] = SaveGame.list_to_vec3(data["position"])
	return entry


static func _text_or_empty(value: Variant) -> String:
	return value if value is String else ""
