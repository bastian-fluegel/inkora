class_name WorldItemsView
extends Node3D
## Zeigt die Gegenstände, die laut Snapshot in der Welt liegen.
##
## Die Grafik kommt aus der Definition (`visual`), die der Server in der
## Begrüßung schickt (Regel 9, ADR-006). Verschwindet eine Platzierung aus
## dem Snapshot, verschwindet auch ihre Grafik.

## Höhe über dem Boden, auf die der Blick zielen soll (etwa Apfelmitte).
const FOCUS_HEIGHT: float = 0.09

var _definitions: Dictionary = {}  # Gegenstands-ID -> Definition
var _visuals: Dictionary = {}      # Platzierungs-ID -> Node3D
var _placements: Dictionary = {}   # Platzierungs-ID -> {"item", "position"}


## `definitions` aus der Begrüßung, `snapshot` = erster Snapshot daraus.
func setup(definitions: Array, snapshot: Dictionary, connection: ServerConnection) -> void:
	for definition: Dictionary in definitions:
		_definitions[definition["id"]] = definition
	_apply(snapshot)
	connection.snapshot_received.connect(_apply)


## Platzierungen als Kandidaten für Interaction.pick_focus.
func focus_candidates() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in _placements:
		var position: Vector3 = _placements[id]["position"]
		result.append({"id": id, "position": position + Vector3(0.0, FOCUS_HEIGHT, 0.0)})
	return result


## Definition des Gegenstands an einer Platzierung, oder {}.
func definition_at(placement_id: String) -> Dictionary:
	if not _placements.has(placement_id):
		return {}
	return _definitions.get(_placements[placement_id]["item"], {})


func _apply(snapshot: Dictionary) -> void:
	var seen: Dictionary = {}
	for placement: Dictionary in snapshot.get("world_items", []):
		var id: String = placement["id"]
		seen[id] = true
		_placements[id] = {"item": placement["item"], "position": placement["position"]}
		if not _visuals.has(id):
			_visuals[id] = _spawn_visual(placement)
		else:
			# Die Welt kann sich verändern (ADR-008): Grafik folgt dem Server.
			(_visuals[id] as Node3D).global_position = placement["position"]
	for id: String in _visuals.keys():
		if not seen.has(id):
			(_visuals[id] as Node3D).queue_free()
			_visuals.erase(id)
			_placements.erase(id)


func _spawn_visual(placement: Dictionary) -> Node3D:
	var definition: Dictionary = _definitions.get(placement["item"], {})
	var visual: Node3D
	var scene: PackedScene = null
	if definition.has("visual"):
		scene = load(definition["visual"]) as PackedScene
	if scene != null:
		visual = scene.instantiate() as Node3D
	if visual == null:
		# Grafik fehlt: lieber sichtbar falsch als unsichtbar.
		push_warning("Grafik für %s fehlt, zeige Ersatz" % placement["item"])
		var fallback := MeshInstance3D.new()
		fallback.mesh = BoxMesh.new()
		(fallback.mesh as BoxMesh).size = Vector3(0.2, 0.2, 0.2)
		visual = fallback
	visual.name = String(placement["id"]).replace(":", "_")
	add_child(visual)
	visual.global_position = placement["position"]
	return visual
