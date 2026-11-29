class_name PlantScatter
extends RefCounted
## Verteilt Pflanzen nach den Streuregeln der Packs (ADR-009).
##
## Packs sagen, was wächst und wie dicht. Wo genau, entscheidet der Kern:
## im Tal, passende Steilheit und Höhe, und frei bleiben Startplatz und
## Platzierungen. Gleicher Seed, gleiche Pflanzen.
##
## Abstände (M6): `spacing` gilt zwischen Pflanzen **derselben Regel** (Baum zu
## Baum, Stamm zu Stamm). Feste Pflanzen (collision_radius > 0) halten
## zusätzlich Abstand zueinander und zu allem anderen, damit nichts in einem
## Stamm oder Felsen wächst. Gras darf also zwischen Bäumen stehen.

const MAX_PLANTS: int = 5000
const TRIES_PER_PLANT: int = 30
## Abstand zum Talrand, an dem nichts mehr wächst.
const EDGE_MARGIN: float = 4.0
## Luft um feste Pflanzen, in der nichts anderes wächst (Meter).
const SOLID_GAP: float = 0.4


## Gibt eine Liste von Pflanzen zurück:
## {"id": "regel#n", "plant": String, "position": Vector3, "rotation": float, "scale": float}.
## `keep_clear`: Bereiche, die frei bleiben: [{"center": Vector2, "radius": float}].
static func scatter(registry: Registry, terrain: ValleyTerrain, world_seed: int,
		keep_clear: Array) -> Array[Dictionary]:
	var plants: Array[Dictionary] = []
	var solid := ObstacleGrid.new()   # feste Pflanzen mit ihrem Radius
	var clear := ObstacleGrid.new()
	for area: Dictionary in keep_clear:
		clear.add(area["center"], area["radius"])
	var limit: float = ValleyTerrain.SIZE * 0.5 - EDGE_MARGIN

	for rule_id: String in registry.ids(InkoraApi.CATEGORY_SCATTER):
		var rule: Dictionary = registry.get_entry(InkoraApi.CATEGORY_SCATTER, rule_id)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, rule_id])
		var spacing: float = rule["spacing"]
		var own := ObstacleGrid.new()     # Punkte dieser Regel (für spacing)
		var radius: float = registry.get_entry(InkoraApi.CATEGORY_PLANTS, rule["plant"]).get("collision_radius", 0.0)
		for n: int in range(int(rule["count"])):
			if plants.size() >= MAX_PLANTS:
				return plants
			for attempt: int in range(TRIES_PER_PLANT):
				var spot := Vector2(rng.randf_range(-limit, limit), rng.randf_range(-limit, limit))
				var slope: float = terrain.gradient_at(spot.x, spot.y).length()
				if slope < float(rule["slope_min"]) or slope > float(rule["slope_max"]):
					continue
				if terrain.water_depth(spot.x, spot.y) > 0.0 or spot.distance_to(ValleyTerrain.POND_CENTER) < ValleyTerrain.POND_RADIUS * 0.85:
					continue
				var height: float = terrain.height_at(spot.x, spot.y)
				if height < float(rule["height_min"]) or height > float(rule["height_max"]):
					continue
				var scale: float = rng.randf_range(float(rule["scale_min"]), float(rule["scale_max"]))
				if clear.blocks(spot, 0.0) or own.blocks(spot, spacing):
					continue
				if solid.blocks(spot, radius * scale + SOLID_GAP):
					continue
				own.add(spot, 0.0)
				if radius > 0.0:
					solid.add(spot, radius * scale)
				plants.append({
					"id": "%s#%d" % [rule_id, n],
					"plant": rule["plant"],
					"position": Vector3(spot.x, height, spot.y),
					"rotation": rng.randf() * TAU,
					"scale": scale,
				})
				break
	return plants
