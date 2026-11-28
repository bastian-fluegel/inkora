class_name WorldState
extends RefCounted
## Zustand der Welt: Seed plus Änderungen. Lebt nur im Server.
##
## Vorerst: welche platzierten Gegenstände noch da sind. Gegessene Äpfel
## sind eine Änderung, die für alle Spieler gilt (ADR-006).

var seed_value: int
var terrain: ValleyTerrain

var _items: Dictionary = {}  # Platzierungs-ID -> {"id", "item", "position", "place"}


func _init(world_seed: int) -> void:
	seed_value = world_seed
	terrain = ValleyTerrain.new(world_seed)


## Legt alle Platzierungen aus der Registry in die Welt, auf den Boden.
func place_items(registry: Registry) -> void:
	for id: String in registry.ids(InkoraApi.CATEGORY_WORLD_ITEMS):
		var placement: Dictionary = registry.get_entry(InkoraApi.CATEGORY_WORLD_ITEMS, id)
		var x: float = placement["x"]
		var z: float = placement["z"]
		_items[id] = {
			"id": id,
			"item": placement["item"],
			"position": Vector3(x, terrain.height_at(x, z), z),
			"place": placement.get("place", ""),
		}


func has_item(placement_id: String) -> bool:
	return _items.has(placement_id)


## Kopie einer Platzierung oder ein leeres Dictionary.
func get_item(placement_id: String) -> Dictionary:
	return (_items.get(placement_id, {}) as Dictionary).duplicate()


func remove_item(placement_id: String) -> void:
	_items.erase(placement_id)


## Kopien aller Platzierungen, sortiert nach ID.
func items() -> Array[Dictionary]:
	var ids: Array = _items.keys()
	ids.sort()
	var result: Array[Dictionary] = []
	for id: String in ids:
		result.append((_items[id] as Dictionary).duplicate())
	return result
