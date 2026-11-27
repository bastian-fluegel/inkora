extends TestCase
## Bewegung als reine Rechnung: Schwerkraft, Laufen, Hänge, Springen.

const DELTA: float = 1.0 / 60.0

var _terrain := ValleyTerrain.new(1)


func _run(state: PlayerState, input: PlayerInput, seconds: float) -> void:
	for i: int in range(roundi(seconds / DELTA)):
		PlayerMotion.step(state, input, _terrain, DELTA)


func test_falls_and_lands_on_ground() -> void:
	var state := PlayerState.new()
	state.position = Vector3(0.0, 20.0, 40.0)
	_run(state, PlayerInput.new(), 3.0)
	check(state.on_floor, "landet auf dem Boden")
	check(is_equal_approx(state.position.y, _terrain.height_at(0.0, 40.0)),
		"steht genau auf der Geländehöhe")


func test_walks_forward_at_walk_speed() -> void:
	var state := _standing_at(Vector2(0.0, 40.0))
	var input := PlayerInput.new()
	input.move = Vector2(0.0, -1.0)  # vorwärts = -z bei yaw 0
	_run(state, input, 2.0)
	var travelled: float = 40.0 - state.position.z
	check(travelled > 6.5 and travelled < 8.0, "läuft in 2 s etwa 7–8 m vorwärts (war %.2f)" % travelled)
	check(absf(state.position.x) < 0.01, "bleibt auf der Linie")


func test_yaw_turns_walking_direction() -> void:
	var state := _standing_at(Vector2(0.0, 40.0))
	var input := PlayerInput.new()
	input.move = Vector2(0.0, -1.0)
	input.yaw = PI / 2.0  # um 90° nach links gedreht → läuft Richtung -x
	_run(state, input, 1.0)
	check(state.position.x < -2.5, "läuft nach links (x war %.2f)" % state.position.x)


func test_steep_wall_stops_climbing() -> void:
	var state := _standing_at(Vector2(60.0, 0.0))
	var input := PlayerInput.new()
	input.move = Vector2(1.0, 0.0)  # nach rechts, auf die Talwand zu
	input.sprint = true
	_run(state, input, 60.0)
	check(state.position.x < ValleyTerrain.SIZE * 0.5 - 10.0,
		"kommt die steile Wand nicht hinauf (x war %.1f)" % state.position.x)
	check(state.position.y < ValleyTerrain.WALL_HEIGHT * 0.6, "bleibt unterhalb des Kamms")


func test_jump_leaves_and_returns_to_ground() -> void:
	var state := _standing_at(Vector2(0.0, 40.0))
	var input := PlayerInput.new()
	input.jump = true
	PlayerMotion.step(state, input, _terrain, DELTA)
	check(not state.on_floor, "hebt ab")
	check(state.velocity.y > 0.0, "steigt")
	_run(state, PlayerInput.new(), 2.0)
	check(state.on_floor, "landet wieder")


func test_same_inputs_same_result() -> void:
	var a := _standing_at(Vector2(0.0, 40.0))
	var b := _standing_at(Vector2(0.0, 40.0))
	var input := PlayerInput.new()
	input.move = Vector2(0.3, -0.8)
	input.yaw = 0.7
	_run(a, input, 3.0)
	_run(b, input, 3.0)
	check(a.position == b.position, "deterministisch")


func _standing_at(xz: Vector2) -> PlayerState:
	var state := PlayerState.new()
	state.position = Vector3(xz.x, _terrain.height_at(xz.x, xz.y), xz.y)
	state.on_floor = true
	return state
