class_name AnimalsView
extends Node3D
## Zeigt die Tiere aus den Snapshots (ADR-012) und belebt sie:
## Bewegung weich zwischen zwei Snapshots, Blickrichtung, Flügelschlag
## (Knoten `WingLeft`/`WingRight` in der Grafik), Wippen beim Laufen,
## Hoppeln bei schnellen kleinen Tieren, Rufe am Ort des Tiers (ADR-014).
## Reine Wahrnehmung.

var _types: Dictionary = {}     # Art-ID -> {"visual", "movement"}
var _animals: Dictionary = {}   # Tier-ID -> {"node", "body", "wings", "from", "to", "heading", "speed", "phase", "movement"}
var _time: float = 0.0
var _calls: Dictionary = {}     # Art-ID -> Array[AudioStream]
## Rufe sind bis hierhin zu hören (Meter).
const CALL_DISTANCE: float = 60.0


func setup(types: Array, snapshot: Dictionary, connection: ServerConnection) -> void:
	for definition: Dictionary in types:
		_types[definition["id"]] = definition
		var streams: Array[AudioStream] = []
		for path: String in definition.get("calls", []):
			var stream: AudioStream = load(path) as AudioStream
			if stream != null:
				streams.append(stream)
		_calls[definition["id"]] = streams
	_apply(snapshot)
	connection.snapshot_received.connect(_apply)


func _apply(snapshot: Dictionary) -> void:
	var seen: Dictionary = {}
	for data: Dictionary in snapshot.get("animals", []):
		var id: String = data["id"]
		seen[id] = true
		if not _animals.has(id):
			var created: Variant = _spawn(data)
			if created == null:
				continue
			_animals[id] = created
		var animal: Dictionary = _animals[id]
		animal["from"] = (animal["node"] as Node3D).position
		animal["to"] = data["position"]
		animal["heading"] = float(data["heading"])
		animal["speed"] = float(data["speed"])
	for id: String in _animals.keys():
		if not seen.has(id):
			(_animals[id]["node"] as Node3D).queue_free()
			_animals.erase(id)


func _spawn(data: Dictionary) -> Variant:
	var definition: Dictionary = _types.get(data["species"], {})
	var scene: PackedScene = load(definition.get("visual", "")) as PackedScene if definition.has("visual") else null
	if scene == null:
		return null
	var node: Node3D = scene.instantiate()
	add_child(node)
	node.position = data["position"]
	node.rotation.y = float(data["heading"])
	var wings: Array[Node3D] = []
	for wing_name: String in ["WingLeft", "WingRight"]:
		var wing: Node3D = node.get_node_or_null(wing_name)
		if wing != null:
			wings.append(wing)
	var voice: AudioStreamPlayer3D = null
	var streams: Array = _calls.get(data["species"], [])
	if not streams.is_empty():
		voice = AudioStreamPlayer3D.new()
		voice.unit_size = 6.0
		voice.max_distance = CALL_DISTANCE
		voice.volume_db = -6.0
		node.add_child(voice)
	var every: float = float(definition.get("call_every", 10.0))
	return {
		"node": node, "wings": wings, "from": data["position"], "to": data["position"],
		"heading": float(data["heading"]), "speed": 0.0, "phase": randf() * TAU,
		"movement": definition.get("movement", "ground"),
		"voice": voice, "calls": streams, "call_every": every, "next_call": randf_range(0.5, every * 1.5),
	}


## Ruft das Tier, wenn seine Zeit gekommen ist; der Abstand schwankt um call_every.
func _maybe_call(animal: Dictionary, delta: float) -> void:
	var voice: AudioStreamPlayer3D = animal["voice"]
	if voice == null:
		return
	animal["next_call"] = float(animal["next_call"]) - delta
	if float(animal["next_call"]) > 0.0:
		return
	var every: float = animal["call_every"]
	animal["next_call"] = randf_range(every * 0.5, every * 1.5)
	var streams: Array = animal["calls"]
	voice.stream = streams[randi() % streams.size()]
	voice.pitch_scale = randf_range(0.92, 1.08)
	voice.play()


func _process(delta: float) -> void:
	_time += delta
	var fraction: float = Engine.get_physics_interpolation_fraction()
	for animal: Dictionary in _animals.values():
		var node: Node3D = animal["node"]
		var position: Vector3 = (animal["from"] as Vector3).lerp(animal["to"], fraction)
		node.rotation.y = lerp_angle(node.rotation.y, float(animal["heading"]), minf(delta * 8.0, 1.0))
		var speed: float = animal["speed"]
		var phase: float = float(animal["phase"]) + _time
		if animal["movement"] == "air":
			_flap(animal, phase, speed)
		elif speed > 0.05:
			# Laufen: kleine Schritte wippen, schnelle kleine Tiere hoppeln.
			var bounce: float = absf(sin(phase * (4.0 + speed * 1.5)))
			position.y += bounce * clampf(speed * 0.03, 0.02, 0.18)
		node.position = position
		_maybe_call(animal, delta)


func _flap(animal: Dictionary, phase: float, speed: float) -> void:
	var wings: Array = animal["wings"]
	if wings.size() < 2:
		return
	# Vögel gleiten zwischendurch, Falter flattern ständig.
	var rate: float = 9.0 if speed > 3.0 else 22.0
	var gliding: bool = speed > 3.0 and sin(phase * 0.6) > 0.3
	var angle: float = 0.15 if gliding else sin(phase * rate) * 0.9
	(wings[0] as Node3D).rotation.z = -angle
	(wings[1] as Node3D).rotation.z = angle
