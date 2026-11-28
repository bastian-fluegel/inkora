class_name PlantScatter
extends RefCounted
## Verteilt Pflanzen nach den Streuregeln der Packs (ADR-009).
##
## Packs sagen, was wächst und wie dicht. Wo genau, entscheidet der Kern:
## im Tal, passende Steilheit und Höhe, Mindestabstand, und frei bleiben
## Startplatz und Platzierungen. Gleicher Seed, gleiche Pflanzen.

const MAX_PLANTS: int = 3000
const TRIES_PER_PLANT: int = 30
## Abstand zum Talrand, an dem nichts mehr wächst.
const EDGE_MARGIN: float = 4.0


## Gibt eine Liste von Pflanzen zurück:
## {"id": "regel#n", "plant": String, "position": Vector3, "rotation": float, "scale": float}.
## `keep_clear`: Bereiche, die frei bleiben: [{"center": Vector2, "radius": float}].
static func scatter(registry: Registry, terrain: ValleyTerrain, world_seed: int,
		keep_clear: Array) -> Array[Dictionary]:
	var plants: Array[Dictionary] = []
	var taken := ObstacleGrid.new()   # Punkte schon gesetzter Pflanzen (Radius 0)
	var clear := ObstacleGrid.new()
	for area: Dictionary in keep_clear:
		clear.add(area["center"], area["radius"])
	var limit: float = ValleyTerrain.SIZE * 0.5 - EDGE_MARGIN

	for rule_id: String in registry.ids(InkoraApi.CATEGORY_SCATTER):
		var rule: Dictionary = registry.get_entry(InkoraApi.CATEGORY_SCATTER, rule_id)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, rule_id])
		var spacing: float = rule["spacing"]
		for n: int in range(int(rule["count"])):
			if plants.size() >= MAX_PLANTS:
				return plants
			for attempt: int in range(TRIES_PER_PLANT):
				var spot := Vector2(rng.randf_range(-limit, limit), rng.randf_range(-limit, limit))
				var slope: float = terrain.gradient_at(spot.x, spot.y).length()
				if slope < float(rule["slope_min"]) or slope > float(rule["slope_max"]):
					continue
				var height: float = terrain.height_at(spot.x, spot.y)
				if height < float(rule["height_min"]) or height > float(rule["height_max"]):
					continue
				if clear.blocks(spot, 0.0) or taken.blocks(spot, spacing):
					continue
				taken.add(spot, 0.0)
				plants.append({
					"id": "%s#%d" % [rule_id, n],
					"plant": rule["plant"],
					"position": Vector3(spot.x, height, spot.y),
					"rotation": rng.randf() * TAU,
					"scale": rng.randf_range(float(rule["scale_min"]), float(rule["scale_max"])),
				})
				break
	return plants
