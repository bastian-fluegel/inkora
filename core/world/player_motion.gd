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


## Rechnet einen Takt der Länge `delta` und ändert `state` direkt.
static func step(state: PlayerState, input: PlayerInput, terrain: ValleyTerrain, delta: float) -> void:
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

	state.position += state.velocity * delta

	var limit: float = ValleyTerrain.SIZE * 0.5 - EDGE_MARGIN
	state.position.x = clampf(state.position.x, -limit, limit)
	state.position.z = clampf(state.position.z, -limit, limit)

	# Auf dem Boden folgt die Figur dem Gelände; in der Luft landet sie darauf.
	var ground: float = terrain.height_at(state.position.x, state.position.z)
	if state.on_floor or state.position.y <= ground:
		state.position.y = ground
		state.velocity.y = 0.0
		state.on_floor = true
