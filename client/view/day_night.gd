class_name DayNight
extends Node
## Tag und Nacht im Client (ADR-011). Die Zeit kommt vom Server
## (`game_hours` im Snapshot); dazwischen läuft sie hier weich weiter.
## Steuert Sonne bzw. Mond, Umgebungslicht, Himmel, Nebel und das Papierlicht
## der Stil-Shader.

## Himmel höchstens so oft neu einfärben (Sekunden), ein neuer Himmel kostet …
const SKY_INTERVAL: float = 0.5
## … und nur, wenn sich die Farbe merklich geändert hat.
const SKY_CHANGE: float = 0.004
const SHADER_GLOBAL_PAPER_LIGHT: StringName = &"paper_light"

var _sun: DirectionalLight3D
var _environment: Environment
var _sky_material: ProceduralSkyMaterial
var _hours: float = 0.0
var _sky_wait: float = 0.0
var _sky_top_shown: Color = Color(0, 0, 0, 0)
var _sky_horizon_shown: Color = Color(0, 0, 0, 0)


func setup(sun: DirectionalLight3D, environment: Environment, connection: ServerConnection,
		start_hours: float) -> void:
	_sun = sun
	_environment = environment
	_sky_material = environment.sky.sky_material as ProceduralSkyMaterial
	_hours = start_hours
	connection.snapshot_received.connect(_on_snapshot)
	_apply(true)


## Stunde des Tages (0–24), wie sie gerade gezeigt wird.
func hour_of_day() -> float:
	return WorldClock.hour_of_day(_hours)


func _on_snapshot(snapshot: Dictionary) -> void:
	_hours = float(snapshot.get("game_hours", _hours))


func _process(delta: float) -> void:
	if _sun == null:
		return
	# Weiterlaufen bis zum nächsten Snapshot (pausiert nicht, wenn das Spiel läuft).
	_hours += WorldClock.to_game_hours(delta)
	_sky_wait -= delta
	_apply(_sky_wait <= 0.0)


func _apply(update_sky: bool) -> void:
	var hour: float = hour_of_day()
	var light: Dictionary = DayNightCurve.sample(hour)
	var direction: Vector3 = DayNightCurve.light_direction(hour)
	# DirectionalLight3D leuchtet entlang seiner −Z-Achse, also vom Licht weg.
	_sun.global_basis = Basis.looking_at(-direction, Vector3.UP)
	_sun.light_color = light["light_color"]
	_sun.light_energy = light["light_energy"]
	_environment.ambient_light_color = light["ambient_color"]
	_environment.ambient_light_energy = light["ambient_energy"]
	var paper_light: Color = light["paper_light"]
	_environment.fog_light_color = Color(InkoraTheme.PAPER) * paper_light
	RenderingServer.global_shader_parameter_set(SHADER_GLOBAL_PAPER_LIGHT, Vector3(paper_light.r, paper_light.g, paper_light.b))
	if update_sky and _sky_material != null:
		_sky_wait = SKY_INTERVAL
		var top: Color = light["sky_top"]
		var horizon: Color = light["sky_horizon"]
		if _color_distance(top, _sky_top_shown) < SKY_CHANGE and _color_distance(horizon, _sky_horizon_shown) < SKY_CHANGE:
			return
		_sky_top_shown = top
		_sky_horizon_shown = horizon
		_sky_material.sky_top_color = light["sky_top"]
		_sky_material.sky_horizon_color = light["sky_horizon"]
		_sky_material.ground_horizon_color = light["sky_horizon"]
		_sky_material.ground_bottom_color = light["sky_horizon"]


static func _color_distance(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
