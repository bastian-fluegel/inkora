class_name WaterView
extends Node3D
## Zeigt den Teich (ADR-013). Reine Darstellung: eine flache Scheibe auf dem
## Wasserspiegel aus der Begrüßung, im Aquarell-Material. Wo das Gelände über
## dem Spiegel liegt, verdeckt es die Fläche; mehr Logik braucht es nicht.

const SHADER: String = "res://client/view/shaders/watercolor_water.gdshader"


## `water` kommt aus der Begrüßung: {"level": float, "drinkable": bool, "label": String}.
func setup(water: Dictionary) -> void:
	if water.is_empty():
		return
	var plane := PlaneMesh.new()
	# Etwas größer als die Mulde, damit der Rand sicher unter dem Ufer liegt;
	# der Shader schneidet außerhalb des Radius ab.
	plane.size = Vector2.ONE * (ValleyTerrain.POND_RADIUS * 2.0 + 1.0)
	plane.subdivide_width = 8
	plane.subdivide_depth = 8
	var material := ShaderMaterial.new()
	material.shader = load(SHADER)
	material.set_shader_parameter(&"pond_center", ValleyTerrain.POND_CENTER)
	material.set_shader_parameter(&"pond_radius", ValleyTerrain.POND_RADIUS)
	var surface := MeshInstance3D.new()
	surface.name = "Surface"
	surface.mesh = plane
	surface.material_override = material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.position = Vector3(ValleyTerrain.POND_CENTER.x, float(water["level"]), ValleyTerrain.POND_CENTER.y)
	add_child(surface)
