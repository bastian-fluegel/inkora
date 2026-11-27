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

var _noise: FastNoiseLite


func _init(seed_value: int) -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = seed_value
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.012
	_noise.fractal_octaves = 4


## Geländehöhe in Metern an der Weltposition (x, z).
func height_at(x: float, z: float) -> float:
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
