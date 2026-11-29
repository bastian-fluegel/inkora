class_name PlayerMotion
extends RefCounted
## Bewegung eines Spielers über das Gelände, als reine Rechnung (ADR-004).
##
## Kennt keine Szenen und keine Physik-Engine. Gleiche Eingaben ergeben immer
## dasselbe Ergebnis, deshalb lässt sie sich headless testen.

const WALK_SPEED: float = 4.0        # Meter pro Sekunde
const SPRINT_SPEED: float = 7.0      # Meter pro Sekunde
const ACCELERATION: float = 10.0     # wie schnell die Figur Tempo aufnimmt
const JUMP_VELOCITY: float = 4.5     # Meter pro Sekunde nach oben
const GRAVITY: float = 9.8           # Meter pro Sekunde²
## Steiler als das (tan 45° = 1) kommt man nicht hinauf.
const MAX_SLOPE: float = 1.0
## Abstand zum Talrand, den die Figur nicht unterschreitet.
const EDGE_MARGIN: float = 1.0
## Radius der Figur auf dem Boden, für Stämme und andere Hindernisse (ADR-009).
const PLAYER_RADIUS: float = 0.35
## Tiefer watet die Figur nicht ins Wasser (ADR-013).
const MAX_WADE_DEPTH: float = 0.9


## Rechnet einen Takt der Länge `delta` und ändert `state` direkt.
## `obstacles` (optional): feste Kreise wie Baumstämme, aus denen die Figur
## herausgeschoben wird.
static func step(state: PlayerState, input: PlayerInput, terrain: ValleyTerrain, delta: float,
		obstacles: ObstacleGrid = null) -> void:
	state.yaw = input.yaw

	# Gewünschte Laufrichtung in Weltkoordinaten.
	var local := Vector3(input.move.x, 0.0, input.move.y)
	var direction: Vector3 = Basis(Vector3.UP, input.yaw) * local
	var speed: float = SPRINT_SPEED if input.sprint else WALK_SPEED
	var horizontal := Vector2(state.velocity.x, state.velocity.z)
	var target := Vector2(direction.x, direction.z) * speed
	horizontal = horizontal.lerp(target, minf(ACCELERATION * delta, 1.0))

	# Zu steile Hänge: den Anteil bergauf wegnehmen, quer und bergab bleibt.
	var gradient: Vector2 = terrain.gradient_at(state.position.x, state.position.z)
	if gradient.length() > MAX_SLOPE:
		var uphill: Vector2 = gradient.normalized()
		var climb: float = horizontal.dot(uphill)
		if climb > 0.0:
			horizontal -= uphill * climb

	state.velocity.x = horizontal.x
	state.velocity.z = horizontal.y

	# Springen und Schwerkraft.
	if state.on_floor and input.jump:
		state.velocity.y = JUMP_VELOCITY
		state.on_floor = false
	elif not state.on_floor:
		state.velocity.y -= GRAVITY * delta

	# Wasser: nur bis zur Watgrenze hinein, dann bleibt die Figur am Rand.
	var next_x: float = state.position.x + state.velocity.x * delta
	var next_z: float = state.position.z + state.velocity.z * delta
	if terrain.water_depth(next_x, next_z) > MAX_WADE_DEPTH \
			and terrain.water_depth(next_x, next_z) > terrain.water_depth(state.position.x, state.position.z):
		state.velocity.x = 0.0
		state.velocity.z = 0.0
	state.position += state.velocity * delta

	var limit: float = ValleyTerrain.SIZE * 0.5 - EDGE_MARGIN
	state.position.x = clampf(state.position.x, -limit, limit)
	state.position.z = clampf(state.position.z, -limit, limit)

	# Stämme: aus dem Kreis herausschieben und nicht weiter hineinlaufen.
	if obstacles != null:
		var pushed: Dictionary = obstacles.push_out(Vector2(state.position.x, state.position.z), PLAYER_RADIUS)
		var point: Vector2 = pushed["point"]
		state.position.x = point.x
		state.position.z = point.y
		var normal: Vector2 = pushed["normal"]
		if normal != Vector2.ZERO:
			var horizontal_velocity := Vector2(state.velocity.x, state.velocity.z)
			var into: float = horizontal_velocity.dot(normal)
			if into < 0.0:
				horizontal_velocity -= normal * into
				state.velocity.x = horizontal_velocity.x
				state.velocity.z = horizontal_velocity.y

	# Auf dem Boden folgt die Figur dem Gelände; in der Luft landet sie darauf.
	var ground: float = terrain.height_at(state.position.x, state.position.z)
	if state.on_floor or state.position.y <= ground:
		state.position.y = ground
		state.velocity.y = 0.0
		state.on_floor = true
