class_name ValleyTerrain
extends RefCounted
## Höhenfeld eines geschlossenen Tals, berechnet aus einem Seed.
##
## Reine Simulation: kennt weder Szenen noch Darstellung. Dieselbe Funktion
## soll später der Server (Wahrheit, Kollision) und der Client (Grafik) nutzen.
## Gleicher Seed ergibt immer dasselbe Tal.

## Kantenlänge des Tals in Metern. Das Tal reicht von -SIZE/2 bis +SIZE/2.
const SIZE: float = 256.0
## Höhe der Talwände am Rand in Metern.
const WALL_HEIGHT: float = 60.0
## Wie stark der Talboden zur Mitte hin flach bleibt (höher = breiterer Boden).
const WALL_EXPONENT: float = 4.0
## Leichte Neigung des Talbodens entlang der Talachse (Meter pro Meter).
const FLOOR_TILT: float = 0.02

## Teich im Talboden (ADR-013): Mitte, Radius der Mulde, Tiefe in der Mitte.
const POND_CENTER: Vector2 = Vector2(-22.0, -30.0)
const POND_RADIUS: float = 15.0
const POND_DEPTH: float = 2.4
## Um den Teich wird das Gelände eingeebnet, damit das Ufer überall dicht ist.
const POND_FLAT_RADIUS: float = 22.0
## So weit liegt der Wasserspiegel unter dem eingeebneten Ufer.
const POND_FREEBOARD: float = 0.45

var _noise: FastNoiseLite
var _pond_ground: float
var _water_level: float


func _init(seed_value: int) -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = seed_value
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.012
	_noise.fractal_octaves = 4
	_pond_ground = _base_height(POND_CENTER.x, POND_CENTER.y)
	_water_level = _pond_ground - POND_FREEBOARD


## Geländehöhe in Metern an der Weltposition (x, z), mit Teich-Mulde.
func height_at(x: float, z: float) -> float:
	var distance: float = Vector2(x, z).distance_to(POND_CENTER)
	if distance >= POND_FLAT_RADIUS:
		return _base_height(x, z)
	var flatten: float = 1.0 - smoothstep(POND_RADIUS * 0.9, POND_FLAT_RADIUS, distance)
	var ground: float = lerpf(_base_height(x, z), _pond_ground, flatten)
	var d: float = distance / POND_RADIUS
	var bowl: float = POND_DEPTH * pow(maxf(1.0 - d * d, 0.0), 2.0)
	return ground - bowl


## Höhe des Wasserspiegels im Teich.
func water_level() -> float:
	return _water_level


## Wie tief das Wasser an (x, z) ist; 0 = trocken.
func water_depth(x: float, z: float) -> float:
	if Vector2(x, z).distance_to(POND_CENTER) > POND_RADIUS:
		return 0.0
	return maxf(_water_level - height_at(x, z), 0.0)


## Geländehöhe ohne Teich.
func _base_height(x: float, z: float) -> float:
	var half: float = SIZE * 0.5
	# 0 in der Talmitte, 1 am Rand – quer (x) und an den Enden (z).
	var across: float = clampf(absf(x) / half, 0.0, 1.0)
	var along: float = clampf(absf(z) / half, 0.0, 1.0)
	var walls: float = (pow(across, WALL_EXPONENT) + pow(along, WALL_EXPONENT)) * WALL_HEIGHT
	# Hügel: im Talboden sanft, an den Hängen kräftiger.
	var roughness: float = 2.0 + maxf(across, along) * 10.0
	var hills: float = _noise.get_noise_2d(x, z) * roughness
	return walls + z * FLOOR_TILT + hills


## Steigung an (x, z): Höhenänderung pro Meter in x- und z-Richtung.
## Die Vektorrichtung zeigt bergauf, die Länge ist die Steilheit (1 = 45°).
func gradient_at(x: float, z: float) -> Vector2:
	var step: float = 0.5
	var dx: float = height_at(x + step, z) - height_at(x - step, z)
	var dz: float = height_at(x, z + step) - height_at(x, z - step)
	return Vector2(dx, dz) / (2.0 * step)
