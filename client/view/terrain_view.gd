class_name TerrainView
extends StaticBody3D
## Baut aus einem ValleyTerrain das sichtbare Gelände und seine Kollision.
##
## Hinweis: Bis der lokale Server steht (M1, Schritt 2), liegt die Kollision
## noch im Client. Danach rechnet der Server mit demselben Höhenfeld.

## Abstand der Gitterpunkte in Metern. Kleiner = feiner, aber teurer.
@export var cell_size: float = 2.0

# Palette aus CLAUDE.md, für das Gelände leicht abgewandelt.
const COLOR_FLOOR: Color = Color("efd29b")  # Ocker: Talboden
const COLOR_SLOPE: Color = Color("9fae8a")  # Ocker mit Indigo gemischt: Hänge
const COLOR_HIGH: Color = Color("efe6d2")   # Papier: Kämme laufen ins Papier aus

var _mesh_instance: MeshInstance3D
var _collision: CollisionShape3D


## Erzeugt Gitter, Farben und Kollision. Darf mehrfach aufgerufen werden.
func build(terrain: ValleyTerrain) -> void:
	var mesh: ArrayMesh = _build_mesh(terrain)
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		_mesh_instance.name = "Mesh"
		add_child(_mesh_instance)
		_collision = CollisionShape3D.new()
		_collision.name = "Collision"
		add_child(_collision)
	_mesh_instance.mesh = mesh
	_mesh_instance.material_override = _build_material()
	_collision.shape = mesh.create_trimesh_shape()


func _build_mesh(terrain: ValleyTerrain) -> ArrayMesh:
	var cells: int = int(ValleyTerrain.SIZE / cell_size)
	var half: float = ValleyTerrain.SIZE * 0.5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	for iz: int in range(cells + 1):
		for ix: int in range(cells + 1):
			var x: float = -half + ix * cell_size
			var z: float = -half + iz * cell_size
			var y: float = terrain.height_at(x, z)
			surface.set_color(_color_for(terrain, x, z, y))
			surface.add_vertex(Vector3(x, y, z))

	# Zwei Dreiecke pro Zelle, im Uhrzeigersinn von oben gesehen (Godot-Vorderseite).
	var row: int = cells + 1
	for iz: int in range(cells):
		for ix: int in range(cells):
			var a: int = iz * row + ix
			var b: int = a + 1
			var c: int = a + row
			var d: int = c + 1
			surface.add_index(a)
			surface.add_index(b)
			surface.add_index(d)
			surface.add_index(a)
			surface.add_index(d)
			surface.add_index(c)

	surface.generate_normals()
	return surface.commit()


## Farbe nach Steilheit und Höhe: flach = Ocker, steil = grünlich, hoch = Papier.
func _color_for(terrain: ValleyTerrain, x: float, z: float, y: float) -> Color:
	var step: float = cell_size
	var dx: float = terrain.height_at(x + step, z) - terrain.height_at(x - step, z)
	var dz: float = terrain.height_at(x, z + step) - terrain.height_at(x, z - step)
	var steepness: float = clampf(Vector2(dx, dz).length() / (2.0 * step), 0.0, 1.0)
	var color: Color = COLOR_FLOOR.lerp(COLOR_SLOPE, smoothstep(0.1, 0.6, steepness))
	var height_share: float = clampf(y / ValleyTerrain.WALL_HEIGHT, 0.0, 1.0)
	return color.lerp(COLOR_HIGH, smoothstep(0.5, 1.0, height_share))


func _build_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	# Die Palette ist in sRGB angegeben; ohne diesen Schalter wirkt alles ausgewaschen.
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	# Papier glänzt nicht.
	material.metallic_specular = 0.0
	return material
