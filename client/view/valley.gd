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
@onready var _loading: LoadingScreen = $UI/LoadingScreen
@onready var _title: TitleScreen = $UI/TitleScreen
@onready var _day_night: DayNight = $DayNight
@onready var _animals: AnimalsView = $Animals

var _connection: ServerConnection


func _ready() -> void:
	# Einstellungen dieses Rechners zuerst, damit schon das erste Bild stimmt.
	var settings := ClientSettings.new()
	settings.load_from_disk()
	settings.apply()
	# Erst den Ladebildschirm zeigen, dann Gelände und Pflanzen bauen.
	get_tree().paused = true
	await get_tree().process_frame
	await get_tree().process_frame

	var server := LocalServer.new()
	server.name = "LocalServer"
	# Einzelspieler: ein Spielstand auf diesem Rechner (ADR-010).
	server.save_path = SaveGame.DEFAULT_PATH
	add_child(server)

	var connection := LocalConnection.new(server)
	var welcome: Dictionary = connection.join()
	_connection = connection
	_pause_menu.setup(settings, connection, _journal)
	var terrain := ValleyTerrain.new(welcome["world_seed"])
	_terrain_view.build(terrain)
	var water_view := WaterView.new()
	water_view.name = "Water"
	add_child(water_view)
	water_view.setup(welcome.get("water", {}))
	_plants.setup(welcome["plant_types"], welcome["plants"])
	_day_night.setup($Sun, ($WorldEnvironment as WorldEnvironment).environment, connection,
		float(welcome["snapshot"].get("game_hours", 0.0)))
	_world_items.setup(welcome["items"], welcome["snapshot"], connection)
	_animals.setup(welcome.get("animal_types", []), welcome["snapshot"], connection)
	_player.setup(connection, _input, _world_items, welcome, terrain)
	var sounds := SoundScape.new()
	sounds.name = "Sounds"
	add_child(sounds)
	sounds.setup(welcome, _player, terrain, _day_night)
	_journal.setup(connection)
	_hud.setup(welcome, connection, _player)
	_hud.menu_requested.connect(_pause_menu.open)
	_hud.journal_requested.connect(_journal.toggle)
	_journal.message.connect(_hud.toast)
	if not String(welcome.get("notice", "")).is_empty():
		_hud.toast(welcome["notice"], 12.0)

	# Titelbildschirm über der Welt; die Kamera kreist um den Platz des Spielers.
	var title_camera := Camera3D.new()
	title_camera.name = "TitleCamera"
	title_camera.fov = 70.0
	title_camera.far = 600.0
	add_child(title_camera)
	var focus: Vector3 = welcome["snapshot"]["position"]
	_title.setup(title_camera, _player.get_node("Head/Camera"), _hud, _pause_menu, focus)
	_pause_menu.title_requested.connect(func() -> void: _title.show_title(true))
	_title.show_title(bool(welcome.get("resumed", false)))
	_loading.finish()


func _exit_tree() -> void:
	InkoraTheme.release()


## Beim Schließen des Fensters nichts verlieren (ADR-010).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _connection != null:
		_connection.request_save()
