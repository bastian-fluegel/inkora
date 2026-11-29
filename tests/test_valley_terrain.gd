extends TestCase
## Höhenfeld des Tals.

const HALF: float = ValleyTerrain.SIZE * 0.5


func test_same_seed_same_valley() -> void:
	var a := ValleyTerrain.new(1)
	var b := ValleyTerrain.new(1)
	check(is_equal_approx(a.height_at(12.3, -45.6), b.height_at(12.3, -45.6)),
		"gleicher Seed ergibt dieselbe Höhe")


func test_other_seed_other_valley() -> void:
	var a := ValleyTerrain.new(1)
	var other := ValleyTerrain.new(2)
	check(not is_equal_approx(a.height_at(12.3, -45.6), other.height_at(12.3, -45.6)),
		"anderer Seed ergibt ein anderes Tal")


func test_walls_rise_above_floor() -> void:
	var t := ValleyTerrain.new(1)
	var floor_height: float = t.height_at(0.0, 0.0)
	check(t.height_at(HALF, 0.0) > floor_height + 40.0, "Talwand quer zur Achse")
	check(t.height_at(0.0, HALF) > floor_height + 40.0, "Talende")
	check(absf(floor_height) < 5.0, "Talboden in der Mitte nahe Höhe 0")


func test_pond_holds_water_and_the_rest_stays_dry() -> void:
	var terrain := ValleyTerrain.new(7)
	var center: Vector2 = ValleyTerrain.POND_CENTER
	check(terrain.water_depth(center.x, center.y) > 1.5, "in der Teichmitte ist es tief")
	check(terrain.water_depth(0.0, 40.0) == 0.0, "am Startplatz ist es trocken")
	var shore: Vector2 = center + Vector2(ValleyTerrain.POND_RADIUS, 0.0)
	check(terrain.height_at(shore.x, shore.y) > terrain.water_level(), "das Ufer liegt über dem Wasserspiegel")
	var dry_ring: bool = true
	for i: int in range(36):
		var edge: Vector2 = center + Vector2.from_angle(TAU * i / 36.0) * (ValleyTerrain.POND_RADIUS - 0.1)
		if terrain.water_depth(edge.x, edge.y) > 0.0:
			dry_ring = false
	check(dry_ring, "rundum dichtes Ufer: am Rand der Mulde kein Wasser")


func test_gradient_points_uphill() -> void:
	var t := ValleyTerrain.new(1)
	var gradient: Vector2 = t.gradient_at(100.0, 0.0)
	check(gradient.x > 0.0, "am rechten Hang zeigt die Steigung nach außen (bergauf)")
	check(gradient.length() > ValleyTerrain.new(1).gradient_at(0.0, 0.0).length(),
		"Hang ist steiler als der Talboden")
