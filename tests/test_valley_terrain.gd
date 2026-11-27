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


func test_gradient_points_uphill() -> void:
	var t := ValleyTerrain.new(1)
	var gradient: Vector2 = t.gradient_at(100.0, 0.0)
	check(gradient.x > 0.0, "am rechten Hang zeigt die Steigung nach außen (bergauf)")
	check(gradient.length() > ValleyTerrain.new(1).gradient_at(0.0, 0.0).length(),
		"Hang ist steiler als der Talboden")
