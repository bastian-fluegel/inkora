extends Node3D
## Hauptszene für M1: startet den eingebauten Server und zeigt das Tal.
##
## Auch im Einzelspieler läuft alles über den lokalen Server (Regel 1).
## Der Client bekommt den Seed vom Server und baut daraus nur die Grafik.

@onready var _terrain_view: TerrainView = $Terrain
@onready var _player: FirstPersonPlayer = $Player
@onready var _input: InputCollector = $Input
@onready var _needs_panel: NeedsPanel = $UI/NeedsPanel
@onready var _world_items: WorldItemsView = $WorldItems
@onready var _hint: InteractionHint = $UI/InteractionHint
@onready var _journal: JournalPanel = $UI/JournalPanel
@onready var _note_hint: NoteHint = $UI/NoteHint
@onready var _pause_menu: PauseMenu = $UI/PauseMenu
@onready var _plants: PlantsView = $Plants


func _ready() -> void:
	# Einstellungen dieses Rechners zuerst, damit schon das erste Bild stimmt.
	var settings := ClientSettings.new()
	settings.load_from_disk()
	settings.apply()
	_pause_menu.setup(settings)

	var server := LocalServer.new()
	server.name = "LocalServer"
	add_child(server)

	var connection := LocalConnection.new(server)
	var welcome: Dictionary = connection.join()
	_terrain_view.build(ValleyTerrain.new(welcome["world_seed"]))
	_plants.setup(welcome["plant_types"], welcome["plants"])
	_world_items.setup(welcome["items"], welcome["snapshot"], connection)
	_player.setup(connection, _input, _world_items, welcome)
	_player.focus_changed.connect(_hint.show_focus)
	_needs_panel.setup(welcome["needs"], connection)
	_journal.setup(connection)
	_note_hint.setup(connection)
