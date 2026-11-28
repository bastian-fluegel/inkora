extends TestCase
## Kernregel: Was niemand lesbar notiert hat, kann sich verändern (ADR-008).

const ROUNDS: int = 20
const RADIUS: float = 8.0

var _drifted: Array[Dictionary] = []


func _world(seed_value: int = 1, radius: float = RADIUS) -> WorldState:
	var registry := Registry.new()
	var placement: Dictionary = {"id": "t:apple_here", "item": "t:apple", "x": 0.0, "z": 0.0}
	if radius > 0.0:
		placement["drift_radius"] = radius
	registry.register(InkoraApi.CATEGORY_WORLD_ITEMS, placement)
	var world := WorldState.new(seed_value)
	world.place_items(registry)
	return world


func _drift_system() -> DriftSystem:
	var events := EventBus.new()
	events.subscribe(DriftSystem.EVENT_ITEM_DRIFTED, func(p: Dictionary) -> void: _drifted.append(p))
	return DriftSystem.new(events)


## Spieler weit weg (80 m), Blick zum Apfel: außer Sicht, weil zu weit.
func _far_player() -> PlayerState:
	var state := PlayerState.new()
	state.position = Vector3(0.0, 0.0, 80.0)
	return state


func _position(world: WorldState) -> Vector3:
	return world.get_item("t:apple_here")["position"]


func test_unnoted_unseen_item_drifts_within_its_radius() -> void:
	var world: WorldState = _world()
	var drift: DriftSystem = _drift_system()
	var anchor: Vector3 = _position(world)
	var moves: int = 0
	for i: int in range(ROUNDS):
		moves += drift.drift(world, [_far_player()]).size()
		var offset := Vector2(_position(world).x - anchor.x, _position(world).z - anchor.z)
		check(offset.length() <= RADIUS + 0.001, "bleibt im Radius um den Ursprung (war %.2f m)" % offset.length())
	check(moves >= 3, "wandert in %d Runden mehrmals (war %d)" % [ROUNDS, moves])
	check(_drifted.size() == moves, "pro Verschiebung ein core:world_item_drifted")


func test_legibly_noted_item_stays() -> void:
	var world: WorldState = _world()
	var drift: DriftSystem = _drift_system()
	var player: PlayerState = _far_player()
	player.journal.append({"id": 1, "text": "Apfel.", "ink": 0.2, "source": "t:apple_here"})
	var before: Vector3 = _position(world)
	for i: int in range(ROUNDS):
		drift.drift(world, [player])
	check(_position(world) == before, "notiert und lesbar: bleibt, wo er ist")


func test_faded_note_no_longer_protects() -> void:
	var world: WorldState = _world()
	var drift: DriftSystem = _drift_system()
	var player: PlayerState = _far_player()
	player.journal.append({"id": 1, "text": "Apfel.", "ink": 0.0, "source": "t:apple_here"})
	var moves: int = 0
	for i: int in range(ROUNDS):
		moves += drift.drift(world, [player]).size()
	check(moves > 0, "verblasst: darf wieder wandern")


func test_note_of_another_player_also_protects() -> void:
	var world: WorldState = _world()
	var drift: DriftSystem = _drift_system()
	var writer: PlayerState = _far_player()
	writer.journal.append({"id": 1, "text": "Apfel.", "ink": 1.0, "source": "t:apple_here"})
	var before: Vector3 = _position(world)
	for i: int in range(ROUNDS):
		drift.drift(world, [_far_player(), writer])
	check(_position(world) == before, "irgendein Spieler mit lesbarem Eintrag genügt")


func test_item_in_sight_stays() -> void:
	var world: WorldState = _world()
	var drift: DriftSystem = _drift_system()
	var watcher := PlayerState.new()
	watcher.position = Vector3(0.0, 0.0, 30.0)  # 30 m davor, Blick nach -z
	var before: Vector3 = _position(world)
	for i: int in range(ROUNDS):
		drift.drift(world, [watcher])
	check(_position(world) == before, "wer hinschaut, sieht nichts wandern")


func test_new_spot_is_out_of_sight_too() -> void:
	var world: WorldState = _world(3, 20.0)
	var drift: DriftSystem = _drift_system()
	var player := PlayerState.new()
	player.position = Vector3(0.0, 0.0, 50.0)
	player.yaw = PI  # schaut weg vom Apfel (nach +z)
	for i: int in range(ROUNDS):
		drift.drift(world, [player])
		check(not DriftSystem.is_seen_by(player, _position(world)), "neuer Ort liegt außer Sicht")


func test_items_without_radius_never_move() -> void:
	var world: WorldState = _world(1, 0.0)
	var drift: DriftSystem = _drift_system()
	var before: Vector3 = _position(world)
	for i: int in range(ROUNDS):
		drift.drift(world, [_far_player()])
	check(_position(world) == before, "ohne drift_radius fest")


func test_drift_is_repeatable_with_the_same_seed() -> void:
	var a: WorldState = _world(7)
	var b: WorldState = _world(7)
	var drift: DriftSystem = _drift_system()
	for i: int in range(ROUNDS):
		drift.drift(a, [_far_player()])
		drift.drift(b, [_far_player()])
	check(_position(a) == _position(b), "gleicher Seed, gleiche Wanderung")


func test_journal_entries_never_change() -> void:
	var world: WorldState = _world()
	var drift: DriftSystem = _drift_system()
	var player: PlayerState = _far_player()
	var entry: Dictionary = {"id": 1, "text": "Apfel hier.", "ink": 0.0, "source": "t:apple_here",
		"position": Vector3(0, 0, 0), "place": "am Bach"}
	player.journal.append(entry.duplicate())
	for i: int in range(ROUNDS):
		drift.drift(world, [player])
	check(player.journal[0] == entry, "Eintrag bleibt Wort für Wort, wie er geschrieben wurde")


func test_sight_rules() -> void:
	var player := PlayerState.new()  # bei (0, 0, 0), Blick nach -z
	check(DriftSystem.is_seen_by(player, Vector3(0, 0, -30)), "30 m geradeaus: gesehen")
	check(not DriftSystem.is_seen_by(player, Vector3(0, 0, -70)), "70 m geradeaus: im Nebel")
	check(not DriftSystem.is_seen_by(player, Vector3(0, 0, 20)), "20 m hinter dir: nicht gesehen")
	check(DriftSystem.is_seen_by(player, Vector3(0, 0, 4)), "4 m hinter dir: zu nah, zählt als gesehen")
	check(not DriftSystem.is_seen_by(player, Vector3(30, 0, -5)), "weit seitlich: nicht gesehen")
