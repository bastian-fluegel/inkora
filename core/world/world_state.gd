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

var _items: Dictionary = {}  # Platzierungs-ID -> {"id", "item", "position", "place"}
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


func has_item(placement_id: String) -> bool:
	return _items.has(placement_id)


## Kopie einer Platzierung oder ein leeres Dictionary.
func get_item(placement_id: String) -> Dictionary:
	return (_items.get(placement_id, {}) as Dictionary).duplicate()


func remove_item(placement_id: String) -> void:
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
