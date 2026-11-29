extends Node3D
## Hauptszene für M1: startet den eingebauten Server und zeigt das Tal.
##
## Auch im Einzelspieler läuft alles über den lokalen Server (Regel 1).
## Der Client bekommt den Seed vom Server und baut daraus nur die Grafik.

@onready var _terrain_view: TerrainView = $Terrain
@onready var _player: FirstPersonPlayer = $Player
@onready var _input: InputCollector = $Input
@onready var _world_items: WorldItemsView = $WorldItems
@onready var _hud: Hud = $UI/Hud
@onready var _journal: JournalPanel = $UI/JournalPanel
@onready var _pause_menu: PauseMenu = $UI/PauseMenu
@onready var _plants: PlantsView = $Plants

var _connection: ServerConnection


func _ready() -> void:
	# Einstellungen dieses Rechners zuerst, damit schon das erste Bild stimmt.
	var settings := ClientSettings.new()
	settings.load_from_disk()
	settings.apply()

	var server := LocalServer.new()
	server.name = "LocalServer"
	# Einzelspieler: ein Spielstand auf diesem Rechner (ADR-010).
	server.save_path = SaveGame.DEFAULT_PATH
	add_child(server)

	var connection := LocalConnection.new(server)
	var welcome: Dictionary = connection.join()
	_connection = connection
	_pause_menu.setup(settings, connection)
	_terrain_view.build(ValleyTerrain.new(welcome["world_seed"]))
	_plants.setup(welcome["plant_types"], welcome["plants"])
	_world_items.setup(welcome["items"], welcome["snapshot"], connection)
	_player.setup(connection, _input, _world_items, welcome)
	_journal.setup(connection)
	_journal.theme = InkoraTheme.get_theme()
	_pause_menu.theme = InkoraTheme.get_theme()
	_hud.setup(welcome, connection, _player)
	_hud.menu_requested.connect(_pause_menu.open)
	_hud.journal_requested.connect(_journal.toggle)
	_journal.message.connect(_hud.toast)
	if not String(welcome.get("notice", "")).is_empty():
		_hud.toast(welcome["notice"], 12.0)


## Beim Schließen des Fensters nichts verlieren (ADR-010).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _connection != null:
		_connection.request_save()
