extends Node3D
## Hauptszene für M1: ein kleines Tal, durch das man in First-Person läuft.

## Seed des Tals. Später kommt er aus dem Weltzustand (core/world) vom Server.
@export var world_seed: int = 1
## Startpunkt im Tal (x, z); die Höhe ergibt sich aus dem Gelände.
@export var spawn_xz: Vector2 = Vector2(0.0, 40.0)

@onready var _terrain_view: TerrainView = $Terrain
@onready var _player: FirstPersonPlayer = $Player


func _ready() -> void:
	var terrain := ValleyTerrain.new(world_seed)
	_terrain_view.build(terrain)
	var ground: float = terrain.height_at(spawn_xz.x, spawn_xz.y)
	_player.set_spawn(Vector3(spawn_xz.x, ground + 1.0, spawn_xz.y))
