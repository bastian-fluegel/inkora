extends SceneTree
## Prüft das Höhenfeld des Tals.
## Aufruf: godot --headless --script res://tests/test_valley_terrain.gd


func _init() -> void:
	var failures: int = 0
	var a := ValleyTerrain.new(1)
	var b := ValleyTerrain.new(1)
	var other := ValleyTerrain.new(2)
	var half: float = ValleyTerrain.SIZE * 0.5

	failures += _check(is_equal_approx(a.height_at(12.3, -45.6), b.height_at(12.3, -45.6)),
		"gleicher Seed ergibt dieselbe Höhe")
	failures += _check(not is_equal_approx(a.height_at(12.3, -45.6), other.height_at(12.3, -45.6)),
		"anderer Seed ergibt ein anderes Tal")
	failures += _check(a.height_at(half, 0.0) > a.height_at(0.0, 0.0) + 40.0,
		"Talwand quer zur Achse liegt deutlich über dem Talboden")
	failures += _check(a.height_at(0.0, half) > a.height_at(0.0, 0.0) + 40.0,
		"Talende liegt deutlich über dem Talboden")
	failures += _check(absf(a.height_at(0.0, 0.0)) < 5.0,
		"Talboden in der Mitte liegt nahe Höhe 0")

	if failures == 0:
		print("OK: test_valley_terrain")
	quit(failures)


func _check(condition: bool, label: String) -> int:
	if condition:
		return 0
	push_error("FEHLER: " + label)
	return 1
