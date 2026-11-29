extends TestCase
## Tiere (ADR-012): wandern, fliehen, fliegen, ruhen außerhalb ihrer Zeit.

const DELTA: float = 1.0 / 30.0


func _setup(flee_distance: float = 10.0, movement: String = "ground", active: String = "always") -> Array:
	var registry := Registry.new()
	registry.register(InkoraApi.CATEGORY_ANIMALS, {
		"id": "t:fox", "name": "Fuchs", "visual": "", "movement": movement, "count": 4,
		"speed": 1.2, "flee_speed": 5.0, "flee_distance": flee_distance, "active": active,
		"flight_height": [8.0, 12.0],
	})
	var world := WorldState.new(3)
	var animals := AnimalSystem.new(registry)
	animals.spawn(world)
	return [animals, world]


func _run(animals: AnimalSystem, world: WorldState, players: Array, seconds: float, hour: float = 12.0) -> void:
	for i: int in range(roundi(seconds / DELTA)):
		animals.update(world, players, DELTA, hour)


func test_spawn_is_repeatable_and_on_the_ground() -> void:
	var a: Array = _setup()
	var b: Array = _setup()
	check((a[0] as AnimalSystem).all() == (b[0] as AnimalSystem).all(), "gleicher Seed, gleiche Tiere")
	var world: WorldState = a[1]
	for animal: Dictionary in (a[0] as AnimalSystem).all():
		var p: Vector3 = animal["position"]
		check(is_equal_approx(p.y, world.terrain.height_at(p.x, p.z)), "steht auf dem Boden")


func test_animals_wander_and_stay_in_the_valley() -> void:
	var setup: Array = _setup()
	var animals: AnimalSystem = setup[0]
	var start: Array[Dictionary] = animals.all()
	_run(animals, setup[1], [], 60.0)
	var moved: int = 0
	var limit: float = ValleyTerrain.SIZE * 0.5
	for i: int in range(start.size()):
		var p: Vector3 = animals.all()[i]["position"]
		check(absf(p.x) < limit and absf(p.z) < limit, "bleibt im Tal")
		if p.distance_to(start[i]["position"]) > 2.0:
			moved += 1
	check(moved >= 3, "die meisten sind gewandert (%d von 4)" % moved)


func test_animals_flee_from_a_player() -> void:
	var setup: Array = _setup(10.0)
	var animals: AnimalSystem = setup[0]
	var fox: Vector3 = animals.all()[0]["position"]
	var player := PlayerState.new()
	player.position = fox + Vector3(4.0, 0.0, 0.0)  # 4 m daneben
	_run(animals, setup[1], [player], 2.0)
	var after: Vector3 = animals.all()[0]["position"]
	var before_distance: float = Vector2(fox.x - player.position.x, fox.z - player.position.z).length()
	var after_distance: float = Vector2(after.x - player.position.x, after.z - player.position.z).length()
	check(after_distance > before_distance + 4.0, "rennt weg (%.1f → %.1f m)" % [before_distance, after_distance])


func test_flee_distance_zero_never_flees() -> void:
	var setup: Array = _setup(0.0)
	var animals: AnimalSystem = setup[0]
	var player := PlayerState.new()
	player.position = animals.all()[0]["position"]
	_run(animals, setup[1], [player], 0.5)
	check(animals.all()[0].get("mode") != "flee", "ohne Fluchtabstand keine Flucht")


func test_flyers_keep_their_height() -> void:
	var setup: Array = _setup(0.0, "air")
	var animals: AnimalSystem = setup[0]
	var world: WorldState = setup[1]
	_run(animals, world, [], 20.0)
	for animal: Dictionary in animals.all():
		var p: Vector3 = animal["position"]
		var above: float = p.y - world.terrain.height_at(p.x, p.z)
		check(above > 4.0 and above < 16.0, "fliegt in der Höhe (%.1f m)" % above)


func test_day_animals_rest_at_night() -> void:
	var setup: Array = _setup(10.0, "air", "day")
	var animals: AnimalSystem = setup[0]
	_run(animals, setup[1], [], 0.2, 23.0)
	check(animals.snapshot().is_empty(), "nachts nicht zu sehen")
	_run(animals, setup[1], [], 0.2, 12.0)
	check(animals.snapshot().size() == 4, "tagsüber alle da")
