class_name ObstacleGrid
extends RefCounted
## Kreise auf dem Boden (z. B. Baumstämme), in einem Raster abgelegt, damit
## die Suche nach Nachbarn schnell bleibt (ADR-009).

const CELL_SIZE: float = 8.0

var _cells: Dictionary = {}   # Vector2i -> Array[Dictionary] {"center": Vector2, "radius": float}
var _max_radius: float = 0.0
var _count: int = 0


func add(center: Vector2, radius: float) -> void:
	var cell: Vector2i = _cell_of(center)
	var bucket: Array = _cells.get(cell, [])
	bucket.append({"center": center, "radius": radius})
	_cells[cell] = bucket
	_max_radius = maxf(_max_radius, radius)
	_count += 1


func size() -> int:
	return _count


## Alle Kreise, die näher als `reach` (plus ihr eigener Radius) an `point` liegen könnten.
func near(point: Vector2, reach: float) -> Array:
	var result: Array = []
	var span: float = reach + _max_radius
	var low: Vector2i = _cell_of(point - Vector2(span, span))
	var high: Vector2i = _cell_of(point + Vector2(span, span))
	for x: int in range(low.x, high.x + 1):
		for y: int in range(low.y, high.y + 1):
			result.append_array(_cells.get(Vector2i(x, y), []))
	return result


## Liegt `point` mit Abstand `margin` in einem Kreis?
func blocks(point: Vector2, margin: float) -> bool:
	for obstacle: Dictionary in near(point, margin):
		if point.distance_to(obstacle["center"]) < float(obstacle["radius"]) + margin:
			return true
	return false


## Schiebt einen Kreis (Mittelpunkt `point`, Radius `own_radius`) aus allen
## Hindernissen heraus. Gibt die neue Lage und die Richtung des letzten Stoßes
## zurück: {"point": Vector2, "normal": Vector2} (normal = 0, wenn frei).
func push_out(point: Vector2, own_radius: float) -> Dictionary:
	var normal := Vector2.ZERO
	for obstacle: Dictionary in near(point, own_radius):
		var center: Vector2 = obstacle["center"]
		var min_distance: float = float(obstacle["radius"]) + own_radius
		var offset: Vector2 = point - center
		var distance: float = offset.length()
		if distance >= min_distance:
			continue
		var direction: Vector2 = offset / distance if distance > 0.0001 else Vector2.RIGHT
		point = center + direction * min_distance
		normal = direction
	return {"point": point, "normal": normal}


func _cell_of(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.y / CELL_SIZE))
