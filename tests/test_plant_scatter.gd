extends TestCase
## Pflanzen nach Regeln verteilen, Hindernisse, Kollision (ADR-009).

const DELTA: float = 1.0 / 60.0


func _registry(count: int = 60, extra: Dictionary = {}) -> Registry:
	var registry := Registry.new()
	registry.register(InkoraApi.CATEGORY_PLANTS, {"id": "t:tree", "name": "Baum", "visual": "", "collision_radius": 0.3})
	var rule: Dictionary = {
		"id": "t:trees", "plant": "t:tree", "count": count, "slope_min": 0.0, "slope_max": 0.5,
		"spacing": 5.0, "scale_min": 0.9, "scale_max": 1.1, "height_min": -1000.0, "height_max": 1000.0,
	}
	rule.merge(extra, true)
	registry.register(InkoraApi.CATEGORY_SCATTER, rule)
	return registry


func _scatter(registry: Registry, seed_value: int = 1, keep_clear: Array = []) -> Array[Dictionary]:
	return PlantScatter.scatter(registry, ValleyTerrain.new(seed_value), seed_value, keep_clear)


func test_same_seed_same_plants() -> void:
	var a: Array[Dictionary] = _scatter(_registry(), 4)
	var b: Array[Dictionary] = _scatter(_registry(), 4)
	check(a.size() == b.size() and a == b, "gleicher Seed, gleiche Pflanzen")
	var c: Array[Dictionary] = _scatter(_registry(), 5)
	check(c != a, "anderer Seed, andere Verteilung")


func test_count_and_rules_are_respected() -> void:
	var terrain := ValleyTerrain.new(1)
	var plants: Array[Dictionary] = _scatter(_registry(60))
	check(plants.size() == 60, "alle 60 finden Platz (waren %d)" % plants.size())
	var half: float = ValleyTerrain.SIZE * 0.5 - PlantScatter.EDGE_MARGIN
	for plant: Dictionary in plants:
		var p: Vector3 = plant["position"]
		check(absf(p.x) <= half and absf(p.z) <= half, "im Tal")
		check(terrain.gradient_at(p.x, p.z).length() <= 0.5 + 0.0001, "nicht steiler als erlaubt")
		check(is_equal_approx(p.y, terrain.height_at(p.x, p.z)), "steht auf dem Boden")
		check(float(plant["scale"]) >= 0.9 and float(plant["scale"]) <= 1.1, "Größe im Rahmen")


func test_spacing_is_kept() -> void:
	var plants: Array[Dictionary] = _scatter(_registry(60))
	var closest: float = INF
	for i: int in range(plants.size()):
		for j: int in range(i + 1, plants.size()):
			var a: Vector3 = plants[i]["position"]
			var b: Vector3 = plants[j]["position"]
			closest = minf(closest, Vector2(a.x - b.x, a.z - b.z).length())
	check(closest >= 5.0, "Mindestabstand 5 m (kleinster war %.2f)" % closest)


func test_keep_clear_areas_stay_free() -> void:
	var clear: Array = [{"center": Vector2(0, 40), "radius": 30.0}]
	var plants: Array[Dictionary] = _scatter(_registry(200), 1, clear)
	for plant: Dictionary in plants:
		var p: Vector3 = plant["position"]
		check(Vector2(p.x, p.z).distance_to(Vector2(0, 40)) >= 30.0, "Freifläche bleibt frei")


func test_impossible_rules_place_nothing() -> void:
	var plants: Array[Dictionary] = _scatter(_registry(10, {"height_min": 900.0}))
	check(plants.is_empty(), "keine Höhe passt: nichts wächst")


func test_obstacle_grid_blocks_and_pushes_out() -> void:
	var grid := ObstacleGrid.new()
	grid.add(Vector2(10, 10), 0.5)
	check(grid.blocks(Vector2(10.3, 10), 0.0), "im Kreis: blockiert")
	check(not grid.blocks(Vector2(12, 10), 0.0), "daneben: frei")
	var pushed: Dictionary = grid.push_out(Vector2(10.2, 10), 0.35)
	check(is_equal_approx((pushed["point"] as Vector2).distance_to(Vector2(10, 10)), 0.85), "auf Abstand 0,5 + 0,35 geschoben")
	check(pushed["normal"] == Vector2.RIGHT, "nach außen")


func test_walking_into_a_trunk_stops_at_its_edge() -> void:
	var terrain := ValleyTerrain.new(1)
	var grid := ObstacleGrid.new()
	grid.add(Vector2(0, 30), 0.3)
	var state := PlayerState.new()
	state.position = Vector3(0, terrain.height_at(0, 36), 36)
	state.on_floor = true
	var input := PlayerInput.new()
	input.move = Vector2(0, -1)  # genau auf den Stamm zu
	var closest: float = INF
	for i: int in range(240):
		PlayerMotion.step(state, input, terrain, DELTA, grid)
		closest = minf(closest, Vector2(state.position.x, state.position.z - 30).length())
	check(closest >= 0.3 + PlayerMotion.PLAYER_RADIUS - 0.001, "nie im Stamm (kleinster Abstand %.3f)" % closest)
	check(state.position.z > 30.0, "frontal: bleibt vor dem Stamm stehen")


func test_world_puts_trunks_into_obstacles_but_not_bushes() -> void:
	var registry: Registry = _registry(20)
	registry.register(InkoraApi.CATEGORY_PLANTS, {"id": "t:bush", "name": "Busch", "visual": "", "collision_radius": 0.0})
	registry.register(InkoraApi.CATEGORY_SCATTER, {
		"id": "t:bushes", "plant": "t:bush", "count": 15, "slope_min": 0.0, "slope_max": 0.8,
		"spacing": 3.0, "scale_min": 1.0, "scale_max": 1.0, "height_min": -1000.0, "height_max": 1000.0,
	})
	var world := WorldState.new(1)
	world.place_plants(registry, Vector2(0, 40), 6.0, 2.5)
	check(world.plants().size() == 35, "20 Bäume und 15 Büsche (waren %d)" % world.plants().size())
	check(world.obstacles.size() == 20, "nur die Bäume sind Hindernisse (waren %d)" % world.obstacles.size())
