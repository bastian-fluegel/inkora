class_name SoundScape
extends Node3D
## Was im Tal zu hören ist (ADR-014). Reine Wahrnehmung: liest Begrüßung,
## Tageszeit und die sichtbare Figur, schickt nichts an den Server.
##
## - Umgebung (Rolle `ambient`): Dauerklänge überall, nach Tageszeit überblendet;
##   der Wind schwillt in langsamen Böen an und ab.
## - Wasser (Rolle `water`): Dauerklang, dessen Quelle am nächsten Uferpunkt liegt.
## - Schritte (`steps`, `steps_water`): nach zurückgelegter Strecke.
## Tierrufe spielt AnimalsView am Ort des Tiers.

## Schritte pro Sekunde; die Schrittlänge folgt aus dem Tempo, damit Gehen
## und Rennen nach Gehen und Rennen klingen und sich Schritte nicht abschneiden.
const STEPS_PER_SECOND: float = 2.3
const MIN_STRIDE: float = 0.7
const MAX_STRIDE: float = 2.8
## Überblendung zwischen Tag und Nacht pro Sekunde.
const FADE_PER_SECOND: float = 0.5
## Ab dieser Wassertiefe klingen Schritte nach Wasser.
const WET_DEPTH: float = 0.05
## So viel dB nimmt der Wind in den Böen ab und zu.
const GUST_DB: float = 6.0

var _player: FirstPersonPlayer
var _terrain: ValleyTerrain
var _day_night: DayNight
var _ambient: Array[Dictionary] = []   # {"player": AudioStreamPlayer, "time": String, "volume_db": float, "weight": float}
var _water_player: AudioStreamPlayer3D
var _water_level: float = 0.0
var _steps: Array[AudioStream] = []
var _steps_water: Array[AudioStream] = []
var _step_player: AudioStreamPlayer
var _step_volume: Dictionary = {}       # AudioStream -> volume_db
var _last_feet: Vector3
var _walked: float = 0.0
var _speed: float = 0.0   # geglättetes Tempo in m/s
var _gust: FastNoiseLite
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()


func setup(welcome: Dictionary, player: FirstPersonPlayer, terrain: ValleyTerrain, day_night: DayNight) -> void:
	_player = player
	_terrain = terrain
	_day_night = day_night
	_gust = FastNoiseLite.new()
	_gust.frequency = 0.08
	_rng.randomize()
	var water: Dictionary = welcome.get("water", {})
	_water_level = float(water.get("level", 0.0))
	_step_player = AudioStreamPlayer.new()
	_step_player.name = "Steps"
	add_child(_step_player)
	for sound: Dictionary in welcome.get("sounds", []):
		var stream: AudioStream = load(sound["file"]) as AudioStream
		if stream == null:
			continue
		var volume: float = float(sound.get("volume_db", 0.0))
		match String(sound["role"]):
			"ambient":
				_add_ambient(stream, String(sound.get("time", "always")), volume)
			"water":
				if _water_player == null and not water.is_empty():
					_add_water(stream, volume)
			"steps":
				_steps.append(stream)
				_step_volume[stream] = volume
			"steps_water":
				_steps_water.append(stream)
				_step_volume[stream] = volume
	_last_feet = player.global_position


## Dauerklänge laufen nahtlos im Kreis, auch wenn die Datei das nicht festlegt.
static func looping(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = (stream as AudioStreamWAV).duplicate()
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
		return wav
	if stream is AudioStreamOggVorbis:
		var ogg: AudioStreamOggVorbis = (stream as AudioStreamOggVorbis).duplicate()
		ogg.loop = true
		return ogg
	return stream


## Gewicht eines Tageszeit-Klangs bei dieser Sonnenhöhe (y der Sonnenrichtung).
static func time_weight(time: String, sun_height: float) -> float:
	var night: float = 1.0 - smoothstep(-0.08, 0.12, sun_height)
	match time:
		"day":
			return 1.0 - night
		"night":
			return night
	return 1.0


func _add_ambient(stream: AudioStream, time: String, volume: float) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = looping(stream)
	player.volume_db = -80.0
	add_child(player)
	var weight: float = time_weight(time, _sun_height())
	_ambient.append({"player": player, "time": time, "volume_db": volume, "weight": weight})
	# Nicht alle Schleifen gleichzeitig am Anfang beginnen.
	player.play(_rng.randf() * maxf(stream.get_length() - 0.1, 0.0))


func _add_water(stream: AudioStream, volume: float) -> void:
	_water_player = AudioStreamPlayer3D.new()
	_water_player.name = "Water"
	_water_player.stream = looping(stream)
	_water_player.volume_db = volume
	_water_player.unit_size = 4.0
	_water_player.max_distance = 70.0
	_water_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(_water_player)
	_water_player.global_position = Vector3(ValleyTerrain.POND_CENTER.x, _water_level, ValleyTerrain.POND_CENTER.y)
	_water_player.play(_rng.randf() * maxf(stream.get_length() - 0.1, 0.0))


## Beim Verlassen alle Klänge anhalten und Verweise lösen, sonst hält der
## Audio-Server Wiedergaben über das Ende hinaus fest (Warnungen beim Beenden).
func _exit_tree() -> void:
	for child: Node in get_children():
		if child is AudioStreamPlayer:
			(child as AudioStreamPlayer).stop()
		elif child is AudioStreamPlayer3D:
			(child as AudioStreamPlayer3D).stop()
	_ambient.clear()
	_steps.clear()
	_steps_water.clear()
	_step_volume.clear()
	_player = null
	_terrain = null
	_day_night = null


func _process(delta: float) -> void:
	if _player == null:
		return
	_time += delta
	_update_ambient(delta)
	_update_water()
	_update_steps()


func _sun_height() -> float:
	if _day_night == null:
		return 1.0
	return DayNightCurve.sun_direction(_day_night.hour_of_day()).y


func _update_ambient(delta: float) -> void:
	var sun: float = _sun_height()
	# Böen: langsames Rauschen, dazu oben am Hang etwas mehr Wind.
	var gust: float = _gust.get_noise_1d(_time) * GUST_DB
	var height: float = _player.global_position.y - _water_level
	var exposed: float = clampf(height / 30.0, 0.0, 1.0) * 4.0
	for entry: Dictionary in _ambient:
		var target: float = time_weight(entry["time"], sun)
		entry["weight"] = move_toward(float(entry["weight"]), target, FADE_PER_SECOND * delta)
		var player: AudioStreamPlayer = entry["player"]
		var weight: float = entry["weight"]
		var swell: float = gust + exposed if entry["time"] == "always" else 0.0
		player.volume_db = float(entry["volume_db"]) + swell + linear_to_db(maxf(weight, 0.0001))


## Die Quelle wandert an den Uferpunkt, der dem Spieler am nächsten ist;
## so klingt der ganze Teich, nicht nur seine Mitte.
func _update_water() -> void:
	if _water_player == null:
		return
	var feet := Vector2(_player.global_position.x, _player.global_position.z)
	var offset: Vector2 = feet - ValleyTerrain.POND_CENTER
	var reach: float = minf(offset.length(), ValleyTerrain.POND_RADIUS * 0.75)
	var spot: Vector2 = ValleyTerrain.POND_CENTER + offset.normalized() * reach if offset.length() > 0.01 else ValleyTerrain.POND_CENTER
	_water_player.global_position = Vector3(spot.x, _water_level, spot.y)


func _update_steps() -> void:
	var feet: Vector3 = _player.global_position
	var moved := Vector2(feet.x - _last_feet.x, feet.z - _last_feet.z)
	var step_length: float = moved.length()
	var dt: float = maxf(get_process_delta_time(), 0.0001)
	_last_feet = feet
	if step_length > 3.0:
		return  # Sprung durch Laden oder neues Spiel, kein Schritt
	if not _player.is_on_floor() or step_length < 0.0005:
		return
	_walked += step_length
	_speed = lerpf(_speed, step_length / dt, minf(dt * 6.0, 1.0))
	var stride: float = clampf(_speed / STEPS_PER_SECOND, MIN_STRIDE, MAX_STRIDE)
	if _walked < stride:
		return
	_walked = 0.0
	var wet: bool = _terrain != null and _terrain.water_depth(feet.x, feet.z) > WET_DEPTH
	var choices: Array[AudioStream] = _steps_water if wet and not _steps_water.is_empty() else _steps
	if choices.is_empty():
		return
	var stream: AudioStream = choices[_rng.randi() % choices.size()]
	_step_player.stream = stream
	_step_player.volume_db = float(_step_volume.get(stream, 0.0)) + _rng.randf_range(-2.0, 1.0)
	_step_player.pitch_scale = _rng.randf_range(0.9, 1.1)
	_step_player.play()
