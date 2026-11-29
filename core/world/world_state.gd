class_name WorldState
extends RefCounted
## Zustand der Welt: Seed plus Änderungen. Lebt nur im Server.
##
## Platzierte Gegenstände und was mit ihnen geschah: gegessen (ADR-006) oder
## verschoben, weil niemand sie lesbar notiert hat (ADR-008). Änderungen
## gelten für alle Spieler.

var seed_value: int
var terrain: ValleyTerrain
## Wie viele Drift-Durchgänge die Welt schon erlebt hat (ADR-008).
var drift_rounds: int = 0

## Stämme und andere feste Kreise, an denen man nicht vorbeikommt (ADR-009).
var obstacles: ObstacleGrid = ObstacleGrid.new()

var _items: Dictionary = {}  # Platzierungs-ID -> {"id", "item", "position", "place"}
var _plants: Array[Dictionary] = []
## Gegessene oder sonst entfernte Platzierungen (für den Spielstand, ADR-010).
var _removed: Dictionary = {}  # Platzierungs-ID -> true
## Nur für den Server: Ursprungsort und Drift-Radius je Platzierung.
## Bleibt aus den Snapshots heraus, damit der Client nicht verrät, was wandern kann.
var _drift: Dictionary = {}  # Platzierungs-ID -> {"anchor": Vector3, "radius": float, "moves": int}


func _init(world_seed: int) -> void:
	seed_value = world_seed
	terrain = ValleyTerrain.new(world_seed)


## Legt alle Platzierungen aus der Registry in die Welt, auf den Boden.
func place_items(registry: Registry) -> void:
	for id: String in registry.ids(InkoraApi.CATEGORY_WORLD_ITEMS):
		var placement: Dictionary = registry.get_entry(InkoraApi.CATEGORY_WORLD_ITEMS, id)
		var x: float = placement["x"]
		var z: float = placement["z"]
		var position := Vector3(x, terrain.height_at(x, z), z)
		_items[id] = {
			"id": id,
			"item": placement["item"],
			"position": position,
			"place": placement.get("place", ""),
		}
		var radius: float = placement.get("drift_radius", 0.0)
		if radius > 0.0:
			_drift[id] = {"anchor": position, "radius": radius, "moves": 0}


## Streut die Pflanzen aus den Regeln der Packs (ADR-009). Startplatz und
## Ursprungsorte der Platzierungen bleiben frei. Aufrufen nach place_items().
func place_plants(registry: Registry, spawn: Vector2, spawn_clear: float, item_clear: float) -> void:
	var keep_clear: Array = [{"center": spawn, "radius": spawn_clear}]
	for id: String in _items:
		var position: Vector3 = _items[id]["position"]
		keep_clear.append({"center": Vector2(position.x, position.z), "radius": item_clear})
	_plants = PlantScatter.scatter(registry, terrain, seed_value, keep_clear)
	for plant: Dictionary in _plants:
		var radius: float = registry.get_entry(InkoraApi.CATEGORY_PLANTS, plant["plant"]).get("collision_radius", 0.0)
		if radius > 0.0:
			var position: Vector3 = plant["position"]
			obstacles.add(Vector2(position.x, position.z), radius * float(plant["scale"]))


## Kopien aller Pflanzen.
func plants() -> Array[Dictionary]:
	return _plants.duplicate(true)


func has_item(placement_id: String) -> bool:
	return _items.has(placement_id)


## Kopie einer Platzierung oder ein leeres Dictionary.
func get_item(placement_id: String) -> Dictionary:
	return (_items.get(placement_id, {}) as Dictionary).duplicate()


func remove_item(placement_id: String) -> void:
	if _items.has(placement_id):
		_removed[placement_id] = true
	_items.erase(placement_id)
	_drift.erase(placement_id)


## Kopien aller Platzierungen, sortiert nach ID.
func items() -> Array[Dictionary]:
	var ids: Array = _items.keys()
	ids.sort()
	var result: Array[Dictionary] = []
	for id: String in ids:
		result.append((_items[id] as Dictionary).duplicate())
	return result


## IDs der Platzierungen, die wandern dürfen, sortiert.
func drifting_ids() -> PackedStringArray:
	var ids := PackedStringArray(_drift.keys())
	ids.sort()
	return ids


## Ursprungsort, Radius und bisherige Zahl der Verschiebungen, oder {}.
func drift_info(placement_id: String) -> Dictionary:
	return (_drift.get(placement_id, {}) as Dictionary).duplicate()


## Verschiebt eine Platzierung an (x, z); die Höhe kommt aus dem Gelände.
func move_item(placement_id: String, x: float, z: float) -> void:
	if not _items.has(placement_id):
		return
	_items[placement_id]["position"] = Vector3(x, terrain.height_at(x, z), z)
	if _drift.has(placement_id):
		_drift[placement_id]["moves"] = int(_drift[placement_id]["moves"]) + 1


# --- Spielstand (ADR-010) ---------------------------------------------------

## Was von der Welt gespeichert wird. Gelände und Pflanzen nicht: Sie
## entstehen aus Seed und Packs neu.
func to_save() -> Dictionary:
	var placements: Dictionary = {}
	for id: String in _items:
		var entry: Dictionary = {"present": true, "position": SaveGame.vec3_to_list(_items[id]["position"])}
		if _drift.has(id):
			entry["moves"] = _drift[id]["moves"]
		placements[id] = entry
	for id: String in _removed:
		placements[id] = {"present": false}
	return {"world_seed": seed_value, "drift_rounds": drift_rounds, "placements": placements}


## Übernimmt einen gespeicherten Stand. Aufrufen nach place_items() und
## place_plants(). Gibt Hinweise zurück (z. B. Platzierungen, die es im Pack
## nicht mehr gibt).
func apply_save(data: Dictionary) -> PackedStringArray:
	var notes: PackedStringArray = []
	drift_rounds = int(SaveGame.number(data.get("drift_rounds"), 0.0))
	var placements: Variant = data.get("placements", {})
	if not placements is Dictionary:
		return notes
	for id: Variant in placements:
		var entry: Variant = placements[id]
		if not id is String or not entry is Dictionary:
			continue
		if not _items.has(id):
			notes.append("Platzierung %s gibt es nicht mehr, übersprungen" % id)
			continue
		if not (entry as Dictionary).get("present", true):
			remove_item(id)
			continue
		var position: Vector3 = SaveGame.list_to_vec3(entry.get("position"), _items[id]["position"])
		var limit: float = ValleyTerrain.SIZE * 0.5
		if absf(position.x) <= limit and absf(position.z) <= limit:
			_items[id]["position"] = Vector3(position.x, terrain.height_at(position.x, position.z), position.z)
		if _drift.has(id):
			_drift[id]["moves"] = int(SaveGame.number(entry.get("moves"), 0.0))
	return notes

