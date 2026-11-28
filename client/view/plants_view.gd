class_name PlantsView
extends Node3D
## Zeichnet die Pflanzen aus der Begrüßung (ADR-009).
##
## Jede Pflanzenart hat eine Grafik-Szene aus ihrem Pack (Regel 9). Aus dieser
## Szene wird jedes Mesh-Teil – mit Material, Lage und Schattenwurf – zu einem
## MultiMesh. So bleibt die Grafik eine austauschbare Szene, gezeichnet werden
## aber hunderte Bäume mit wenigen Aufrufen.


## `types`: [{"id", "name", "visual"}], `plants`: [{"plant", "position", "rotation", "scale"}].
func setup(types: Array, plants: Array) -> void:
	var by_type: Dictionary = {}   # Pflanzen-ID -> Array[Transform3D]
	for plant: Dictionary in plants:
		var basis := Basis(Vector3.UP, float(plant["rotation"])).scaled(Vector3.ONE * float(plant["scale"]))
		var placement := Transform3D(basis, plant["position"])
		var list: Array = by_type.get(plant["plant"], [])
		list.append(placement)
		by_type[plant["plant"]] = list
	for definition: Dictionary in types:
		var placements: Array = by_type.get(definition["id"], [])
		if placements.is_empty():
			continue
		_build_type(definition, placements)


func _build_type(definition: Dictionary, placements: Array) -> void:
	var scene: PackedScene = load(definition["visual"]) as PackedScene
	if scene == null:
		push_warning("Grafik für %s fehlt" % definition["id"])
		return
	var root: Node = scene.instantiate()
	for part: MeshInstance3D in _mesh_parts(root):
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = part.mesh
		multimesh.instance_count = placements.size()
		var local: Transform3D = _relative_transform(root, part)
		for i: int in range(placements.size()):
			multimesh.set_instance_transform(i, (placements[i] as Transform3D) * local)
		var instance := MultiMeshInstance3D.new()
		instance.name = "%s_%s" % [String(definition["id"]).replace(":", "_"), part.name]
		instance.multimesh = multimesh
		instance.cast_shadow = part.cast_shadow
		var material: Material = part.material_override
		if material == null:
			material = part.get_surface_override_material(0)
		instance.material_override = material
		add_child(instance)
	root.free()


## Alle MeshInstance3D in der Szene, auch verschachtelt.
func _mesh_parts(node: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		result.append(node)
	for child: Node in node.get_children():
		result.append_array(_mesh_parts(child))
	return result


## Lage eines Teils relativ zur Wurzel der Szene (die Szene hängt nicht im Baum).
func _relative_transform(root: Node, part: Node3D) -> Transform3D:
	var result: Transform3D = part.transform
	var node: Node = part.get_parent()
	while node != null and node != root:
		if node is Node3D:
			result = (node as Node3D).transform * result
		node = node.get_parent()
	return result
