class_name AnimalSystem
extends RefCounted
## Tiere im Tal (ADR-012). Gewaltfrei: Tiere wandern, grasen, fliegen und
## fliehen. Nichts greift an, nichts kann verletzt werden.
##
## Welche Tiere es gibt, bestimmen die Packs. Wo sie sind, rechnet der Server.
## Zufall aus Seed und Tier-ID, also wiederholbar.

const MOVEMENT_GROUND: String = "ground"
const MOVEMENT_AIR: String = "air"
## Wie weit sich ein Tier ein neues Ziel sucht (Meter).
const WANDER_RADIUS: float = 24.0
## Steiler laufen Tiere nicht (1 = 45°).
const MAX_SLOPE: float = 0.8
const EDGE_MARGIN: float = 6.0
## Radius eines laufenden Tiers für Stämme und Felsen.
const BODY_RADIUS: float = 0.4
## Fliehende Tiere halten erst bei diesem Vielfachen des Fluchtabstands an.
const FLEE_HYSTERESIS: float = 2.2

var _registry: Registry
var _animals: Array[Dictionary] = []
var _rngs: Dictionary = {}   # Tier-ID -> RandomNumberGenerator


func _init(registry: Registry) -> void:
	_registry = registry


## Setzt alle Tiere aus den Packs ins Tal (auf flache Stellen, nicht in Stämme).
func spawn(world: WorldState) -> void:
	_animals.clear()
	_rngs.clear()
	var limit: float = ValleyTerrain.SIZE * 0.5 - EDGE_MARGIN
	for species_id: String in _registry.ids(InkoraApi.CATEGORY_ANIMALS):
		var species: Dictionary = _registry.get_entry(InkoraApi.CATEGORY_ANIMALS, species_id)
		for n: int in range(int(species["count"])):
			var id: String = "%s#%d" % [species_id, n]
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([world.seed_value, id])
			_rngs[id] = rng
			var spot := Vector2.ZERO
			for attempt: int in range(40):
				spot = Vector2(rng.randf_range(-limit, limit), rng.randf_range(-limit, limit))
				if world.terrain.gradient_at(spot.x, spot.y).length() <= MAX_SLOPE * 0.7 \
						and world.terrain.water_depth(spot.x, spot.y) <= 0.0 \
						and not world.obstacles.blocks(spot, BODY_RADIUS):
					break
			var animal: Dictionary = {
				"id": id,
				"species": species_id,
				"position": Vector3(spot.x, 0.0, spot.y),
				"heading": rng.randf() * TAU,
				"speed": 0.0,
				"mode": "rest",
				"timer": rng.randf_range(0.0, 3.0),
				"target": spot,
				"height": _pick_height(species, rng),
				"active": true,
			}
			_place_on_ground(animal, species, world)
			_animals.append(animal)


## Ein Takt: jedes Tier entscheidet, ob es ruht, wandert oder flieht, und bewegt sich.
func update(world: WorldState, players: Array, delta: float, hour: float) -> void:
	for animal: Dictionary in _animals:
		var species: Dictionary = _registry.get_entry(InkoraApi.CATEGORY_ANIMALS, animal["species"])
		animal["active"] = _is_active(species["active"], hour)
		if not animal["active"]:
			animal["speed"] = 0.0
			continue
		var rng: RandomNumberGenerator = _rngs[animal["id"]]
		var feet: Vector3 = animal["position"]
		var here := Vector2(feet.x, feet.z)
		# Wer schon flieht, rennt weiter, bis er gut doppelt so weit weg ist.
		var reach: float = float(species["flee_distance"]) * (FLEE_HYSTERESIS if animal["mode"] == "flee" else 1.0)
		var threat: Variant = _nearest_threat(here, players, reach)
		var direction := Vector2.ZERO
		var speed: float = 0.0
		if threat != null:
			# Fliehen: vom Spieler weg, etwas zur Seite, damit es nicht geradlinig wirkt.
			animal["mode"] = "flee"
			var away: Vector2 = (here - (threat as Vector2)).normalized()
			direction = away.rotated(rng.randf_range(-0.3, 0.3))
			speed = species["flee_speed"]
			animal["target"] = here + direction * WANDER_RADIUS * 0.5
		else:
			animal["timer"] = float(animal["timer"]) - delta
			if animal["mode"] == "flee":
				animal["mode"] = "rest"
				animal["timer"] = rng.randf_range(1.0, 3.0)
			if animal["mode"] == "rest":
				if float(animal["timer"]) <= 0.0:
					animal["mode"] = "wander"
					animal["target"] = _pick_target(here, rng)
					animal["height"] = _pick_height(species, rng)
			elif animal["mode"] == "wander":
				var to_target: Vector2 = (animal["target"] as Vector2) - here
				if to_target.length() < 0.8:
					animal["mode"] = "rest"
					animal["timer"] = rng.randf_range(2.0, 7.0) if species["movement"] == MOVEMENT_GROUND else rng.randf_range(0.0, 1.0)
				else:
					direction = to_target.normalized()
					speed = species["speed"]
		if species["movement"] == MOVEMENT_AIR and animal["mode"] != "rest":
			# Flatterweg: kleine Schlenker um die Flugrichtung.
			direction = direction.rotated(sin(float(animal["timer"]) * 7.0 + feet.x) * 0.35)
		_move(animal, species, world, direction, speed, delta, rng)


## Aktive Tiere für den Snapshot (Kopien).
func snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for animal: Dictionary in _animals:
		if animal["active"]:
			result.append({
				"id": animal["id"], "species": animal["species"], "position": animal["position"],
				"heading": animal["heading"], "speed": animal["speed"],
			})
	return result


## Alle Tiere (Kopien), auch ruhende – für Tests und Werkzeuge im Server.
func all() -> Array[Dictionary]:
	return _animals.duplicate(true)


func _move(animal: Dictionary, species: Dictionary, world: WorldState, direction: Vector2,
		speed: float, delta: float, rng: RandomNumberGenerator) -> void:
	animal["speed"] = speed
	if speed <= 0.0 or direction == Vector2.ZERO:
		_place_on_ground(animal, species, world)
		return
	var feet: Vector3 = animal["position"]
	var next := Vector2(feet.x, feet.z) + direction * speed * delta
	var limit: float = ValleyTerrain.SIZE * 0.5 - EDGE_MARGIN
	var blocked: bool = absf(next.x) > limit or absf(next.y) > limit
	if species["movement"] == MOVEMENT_GROUND and not blocked:
		blocked = world.terrain.gradient_at(next.x, next.y).length() > MAX_SLOPE \
				or world.terrain.water_depth(next.x, next.y) > 0.05
		if not blocked:
			next = world.obstacles.push_out(next, BODY_RADIUS)["point"]
	if blocked:
		# Am Rand oder Hang: umdrehen und anderswohin.
		animal["target"] = _pick_target(Vector2(feet.x, feet.z), rng)
		animal["mode"] = "wander"
		return
	animal["heading"] = lerp_angle(float(animal["heading"]), atan2(-direction.x, -direction.y), minf(delta * 6.0, 1.0))
	animal["position"] = Vector3(next.x, feet.y, next.y)
	_place_on_ground(animal, species, world)


func _place_on_ground(animal: Dictionary, species: Dictionary, world: WorldState) -> void:
	var feet: Vector3 = animal["position"]
	var ground: float = world.terrain.height_at(feet.x, feet.z)
	var lift: float = float(animal["height"]) if species["movement"] == MOVEMENT_AIR else 0.0
	# In der Luft weich auf die Zielhöhe zugleiten.
	var y: float = ground + lift
	if species["movement"] == MOVEMENT_AIR:
		y = lerpf(feet.y, y, 0.05) if feet.y != 0.0 else y
	animal["position"] = Vector3(feet.x, y, feet.z)


func _pick_target(here: Vector2, rng: RandomNumberGenerator) -> Vector2:
	var limit: float = ValleyTerrain.SIZE * 0.5 - EDGE_MARGIN
	var angle: float = rng.randf() * TAU
	var distance: float = rng.randf_range(4.0, WANDER_RADIUS)
	var target: Vector2 = here + Vector2(cos(angle), sin(angle)) * distance
	return Vector2(clampf(target.x, -limit, limit), clampf(target.y, -limit, limit))


func _pick_height(species: Dictionary, rng: RandomNumberGenerator) -> float:
	var range: Array = species["flight_height"]
	return rng.randf_range(float(range[0]), float(range[1]))


## Nächster Spieler näher als `distance` (waagerecht), oder null.
func _nearest_threat(here: Vector2, players: Array, distance: float) -> Variant:
	if distance <= 0.0:
		return null
	var best: Variant = null
	var best_distance: float = distance
	for state: PlayerState in players:
		var spot := Vector2(state.position.x, state.position.z)
		var d: float = here.distance_to(spot)
		if d < best_distance:
			best_distance = d
			best = spot
	return best


static func _is_active(active: String, hour: float) -> bool:
	var daytime: bool = hour >= 5.5 and hour < 20.5
	match active:
		"day":
			return daytime
		"night":
			return not daytime
	return true
