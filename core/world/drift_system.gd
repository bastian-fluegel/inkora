class_name DriftSystem
extends RefCounted
## Was niemand lesbar notiert hat, kann sich verändern (Kernregel, ADR-008).
##
## Alle DRIFT_INTERVAL_HOURS Spielstunden bekommt jede wanderfähige Platzierung
## eine Chance, sich innerhalb ihres Radius um den Ursprungsort zu verschieben.
## Sie bleibt, wo sie ist, wenn
## - ein Spieler sie lesbar im Tagebuch hat (Tinte > 0), oder
## - ein Spieler sie gerade sehen könnte.
## Der neue Ort muss ebenfalls außer Sicht liegen und begehbar sein (auch
## nicht in einem Baumstamm).
## Tagebucheinträge werden dabei nie verändert. Der Zufall ist aus Seed,
## Platzierung und Nummer des Durchgangs abgeleitet, also wiederholbar.

## Eine Platzierung hat sich verschoben.
## Nutzdaten: {"placement": String, "from": Vector3, "to": Vector3}.
const EVENT_ITEM_DRIFTED: StringName = &"core:world_item_drifted"

const DRIFT_INTERVAL_HOURS: float = 4.0
## Chance pro Intervall, dass eine freie Platzierung tatsächlich wandert.
const DRIFT_CHANCE: float = 0.5
## Sicht: so weit reicht der Blick (der Nebel schluckt den Rest) …
const SIGHT_DISTANCE: float = 60.0
## … in diesem Winkel links und rechts der Blickrichtung (großzügiger als das Bild).
const SIGHT_HALF_ANGLE: float = deg_to_rad(65.0)
## So nah gilt etwas immer als gesehen, auch hinter dem Spieler.
const NEAR_DISTANCE: float = 6.0
## So oft wird ein neuer Ort gesucht, bevor die Platzierung diesmal bleibt.
const MAX_TRIES: int = 12

var _events: EventBus


func _init(events: EventBus) -> void:
	_events = events


## Ein Drift-Durchgang. `players` sind die PlayerStates aller Spieler.
## Gibt die IDs der verschobenen Platzierungen zurück.
func drift(world: WorldState, players: Array) -> PackedStringArray:
	var moved: PackedStringArray = []
	world.drift_rounds += 1
	var noted: Dictionary = _legibly_noted(players)
	for id: String in world.drifting_ids():
		if noted.has(id):
			continue
		var from: Vector3 = world.get_item(id)["position"]
		if _seen_by_anyone(players, from):
			continue
		var info: Dictionary = world.drift_info(id)
		var rng := RandomNumberGenerator.new()
		# Seed, Platzierung und Durchgang: wiederholbar, aber jedes Mal neu gewürfelt.
		rng.seed = hash([world.seed_value, id, world.drift_rounds])
		if rng.randf() >= DRIFT_CHANCE:
			continue
		var target: Variant = _find_spot(world, players, info, rng)
		if target == null:
			continue
		var spot: Vector2 = target
		world.move_item(id, spot.x, spot.y)
		var to: Vector3 = world.get_item(id)["position"]
		_events.publish(EVENT_ITEM_DRIFTED, {"placement": id, "from": from, "to": to})
		moved.append(id)
	return moved


## Könnte dieser Spieler den Punkt gerade sehen?
static func is_seen_by(state: PlayerState, point: Vector3) -> bool:
	var offset := Vector2(point.x - state.position.x, point.z - state.position.z)
	var distance: float = offset.length()
	if distance <= NEAR_DISTANCE:
		return true
	if distance > SIGHT_DISTANCE:
		return false
	# Blickrichtung wie in PlayerMotion: yaw 0 schaut nach -z.
	var forward := Vector2(-sin(state.yaw), -cos(state.yaw))
	return absf(forward.angle_to(offset)) <= SIGHT_HALF_ANGLE


func _seen_by_anyone(players: Array, point: Vector3) -> bool:
	for state: PlayerState in players:
		if is_seen_by(state, point):
			return true
	return false


## Platzierungen, die irgendein Spieler noch lesbar notiert hat.
func _legibly_noted(players: Array) -> Dictionary:
	var noted: Dictionary = {}
	for state: PlayerState in players:
		for entry: Dictionary in state.journal:
			if float(entry["ink"]) > 0.0 and not String(entry.get("source", "")).is_empty():
				noted[entry["source"]] = true
	return noted


## Sucht einen neuen Ort im Radius um den Ursprung: außer Sicht, im Tal,
## nicht zu steil. Gibt Vector2(x, z) zurück oder null.
func _find_spot(world: WorldState, players: Array, info: Dictionary, rng: RandomNumberGenerator) -> Variant:
	var anchor: Vector3 = info["anchor"]
	var radius: float = info["radius"]
	var limit: float = ValleyTerrain.SIZE * 0.5 - PlayerMotion.EDGE_MARGIN
	for i: int in range(MAX_TRIES):
		var angle: float = rng.randf() * TAU
		var distance: float = sqrt(rng.randf()) * radius  # gleichmäßig über die Fläche
		var x: float = anchor.x + cos(angle) * distance
		var z: float = anchor.z + sin(angle) * distance
		if absf(x) > limit or absf(z) > limit:
			continue
		if world.terrain.gradient_at(x, z).length() > PlayerMotion.MAX_SLOPE:
			continue
		if world.terrain.water_depth(x, z) > 0.0:
			continue  # nicht ins Wasser
		if world.obstacles.blocks(Vector2(x, z), 0.5):
			continue  # nicht in einen Stamm
		if _seen_by_anyone(players, Vector3(x, world.terrain.height_at(x, z), z)):
			continue
		return Vector2(x, z)
	return null
