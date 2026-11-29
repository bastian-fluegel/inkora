class_name TitleScreen
extends Control
## Titelbildschirm wie in Tuschtal: großer Titel über der Spielwelt, die
## Kamera kreist langsam ums Tal, unten „Spielen“ bzw. „Weiterspielen“,
## „Steuerung“ und „Beenden“.
##
## Solange der Titel zu sehen ist, ist das Spiel pausiert (keine Spielzeit
## vergeht) und das HUD ist ausgeblendet. Nur die Titel-Kamera bewegt sich.

signal started

const GAME_NAME: String = "Inkora"
const TAGLINE: String = "Was du nicht aufschreibst, kann sich verändern."
const VERSION: String = "0.5"
## Kreisbahn der Titel-Kamera um den Startplatz.
const ORBIT_RADIUS: float = 16.0
const ORBIT_HEIGHT: float = 7.0
const ORBIT_SPEED: float = 0.06   # Radiant pro Sekunde

var _camera: Camera3D
var _player_camera: Camera3D
var _hud: Control
var _pause_menu: PauseMenu
var _focus: Vector3
var _angle: float = 0.6
var _play_button: HandButton


func _ready() -> void:
	theme = InkoraTheme.get_theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build()


## `camera`: eigene Kamera für die Kreisbahn, `focus`: Punkt, um den sie kreist.
func setup(camera: Camera3D, player_camera: Camera3D, hud: Control, pause_menu: PauseMenu,
		focus: Vector3) -> void:
	_camera = camera
	_camera.process_mode = Node.PROCESS_MODE_ALWAYS
	_player_camera = player_camera
	_hud = hud
	_pause_menu = pause_menu
	_focus = focus


## Zeigt den Titel. `resumable`: Es gibt einen Spielstand, also „Weiterspielen“.
func show_title(resumable: bool) -> void:
	_play_button.set_label("Weiterspielen" if resumable else "Spielen")
	visible = true
	_hud.visible = false
	_pause_menu.blocked = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_camera.current = true
	_place_camera()
	_play_button.grab_focus()


func _start() -> void:
	visible = false
	_hud.visible = true
	_pause_menu.blocked = false
	_player_camera.current = true
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	started.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	_angle += ORBIT_SPEED * delta
	_place_camera()


func _place_camera() -> void:
	if _camera == null:
		return
	_camera.global_position = _focus + Vector3(cos(_angle) * ORBIT_RADIUS, ORBIT_HEIGHT, sin(_angle) * ORBIT_RADIUS)
	_camera.look_at(_focus + Vector3(0, 2.0, 0), Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	# Auf dem Titel öffnet Esc kein Pausenmenü (eine offene Steuerungskarte
	# schließt das Pausenmenü selbst).
	if visible and event.is_action_pressed("menu") and not _pause_menu.is_open():
		get_viewport().set_input_as_handled()


func _build() -> void:
	# Papier oben und unten, in der Mitte frei für die Welt (wie in Tuschtal).
	var wash := TextureRect.new()
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.stretch_mode = TextureRect.STRETCH_SCALE
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.38, 0.55, 1.0])
	gradient.colors = PackedColorArray([
		Color(InkoraTheme.PAPER, 0.6), Color(InkoraTheme.PAPER, 0.0),
		Color(InkoraTheme.PAPER, 0.0), Color(InkoraTheme.PAPER, 0.85)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	texture.height = 256
	wash.texture = texture
	add_child(wash)

	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_top = 56
	column.offset_bottom = -40
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)

	var title := Label.new()
	title.theme_type_variation = &"Title"
	title.add_theme_font_size_override(&"font_size", 128)
	title.add_theme_constant_override(&"line_spacing", -20)
	title.text = GAME_NAME
	# Papier-Umriss: lesbar, auch wenn ein Baum durchs Bild zieht.
	title.add_theme_color_override(&"font_outline_color", Color(InkoraTheme.PAPER, 0.9))
	title.add_theme_constant_override(&"outline_size", 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var tagline := Label.new()
	tagline.theme_type_variation = &"Sub"
	tagline.add_theme_font_size_override(&"font_size", 20)
	tagline.text = TAGLINE
	tagline.add_theme_color_override(&"font_color", InkoraTheme.INK)
	tagline.add_theme_color_override(&"font_outline_color", Color(InkoraTheme.PAPER, 0.9))
	tagline.add_theme_constant_override(&"outline_size", 8)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(tagline)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)

	var menu := VBoxContainer.new()
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.add_theme_constant_override(&"separation", 10)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu.custom_minimum_size.x = 340
	column.add_child(menu)
	_play_button = HandButton.new("Spielen", &"", &"MainButton")
	_play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_button.pressed.connect(_start)
	menu.add_child(_play_button)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 10)
	menu.add_child(row)
	var help := HandButton.new("Steuerung")
	help.pressed.connect(func() -> void: _pause_menu.open_help())
	row.add_child(help)
	var quit := HandButton.new("Beenden")
	quit.pressed.connect(func() -> void: get_tree().quit())
	row.add_child(quit)
	var version := Label.new()
	version.theme_type_variation = &"Sub"
	version.text = "Version %s" % VERSION
	version.add_theme_color_override(&"font_outline_color", Color(InkoraTheme.PAPER, 0.9))
	version.add_theme_constant_override(&"outline_size", 6)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.add_child(version)
