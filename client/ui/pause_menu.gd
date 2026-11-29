class_name PauseMenu
extends Control
## Pausenmenü mit Einstellungen. Öffnen und Schließen mit der Aktion `menu`
## (Esc, Gamepad Start).
##
## Solange es offen ist, ist das Spiel pausiert (auch der lokale Server, es
## vergeht also keine Spielzeit) und die Maus ist frei. Das gilt nur im
## Einzelspieler; im Mehrspieler darf das Menü den Server später nicht anhalten. Bedienbar mit Maus,
## Tastatur und Gamepad: Der Regler hat beim Öffnen den Fokus, links/rechts
## verändert ihn, die Knöpfe reagieren auf die üblichen UI-Aktionen.
##
## Regler „Stil-Stärke“: 0 % = schlichtes, lesbares Bild, 100 % = voller
## Aquarell-Stil (CLAUDE.md: Effekte müssen sich abschwächen lassen).
## Die Einstellung wird beim Schließen gespeichert.
##
## „Spiel beenden“ bittet den Server zu speichern (ADR-010). „Neues Spiel“
## fragt nach, legt den Spielstand beiseite (nie löschen) und startet neu.

const COLOR_PAPER: Color = Color("efe6d2")
const COLOR_INK: Color = Color("2b2622")
const COLOR_OCHRE: Color = Color("efd29b")
const COLOR_INDIGO: Color = Color("3f5f8a")

var _settings: ClientSettings
var _panel: PanelContainer
var _slider: HSlider
var _value_label: Label
var _continue_button: Button
var _connection: ServerConnection
var _buttons: HBoxContainer
var _confirm_row: VBoxContainer
var _cancel_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_panel.visible = false


## Verbindet das Menü mit den Einstellungen (schon geladen und angewendet)
## und mit dem Server (für Speichern und Neues Spiel).
func setup(settings: ClientSettings, connection: ServerConnection) -> void:
	_settings = settings
	_connection = connection
	_slider.set_value_no_signal(roundf(settings.watercolor_strength * 100.0))
	_update_value_label()


func is_open() -> bool:
	return _panel.visible


func open() -> void:
	_panel.visible = true
	_show_confirm(false)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_slider.grab_focus()


func close() -> void:
	_panel.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _settings != null:
		_settings.save_to_disk()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		if is_open():
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func _on_slider_changed(value: float) -> void:
	if _settings != null:
		_settings.set_watercolor_strength(value / 100.0)
	_update_value_label()


func _update_value_label() -> void:
	_value_label.text = "%d %%" % roundi(_slider.value)


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(420, 0)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var paper := StyleBoxFlat.new()
	paper.bg_color = COLOR_PAPER
	paper.border_color = COLOR_INK
	paper.set_border_width_all(1)
	paper.set_content_margin_all(24)
	_panel.add_theme_stylebox_override("panel", paper)
	add_child(_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_panel.add_child(column)

	var title := Label.new()
	title.text = "Pause"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", COLOR_INK)
	column.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)

	var label := Label.new()
	label.text = "Stil-Stärke"
	label.add_theme_color_override("font_color", COLOR_INK)
	row.add_child(label)

	_slider = HSlider.new()
	_slider.min_value = 0.0
	_slider.max_value = 100.0
	_slider.step = 5.0
	_slider.value = 100.0
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.add_theme_stylebox_override("slider", _box(COLOR_OCHRE, COLOR_INK, 6))
	_slider.add_theme_stylebox_override("grabber_area", _box(COLOR_INDIGO, COLOR_INK, 6))
	_slider.add_theme_stylebox_override("grabber_area_highlight", _box(COLOR_INDIGO, COLOR_INK, 6))
	_slider.value_changed.connect(_on_slider_changed)
	row.add_child(_slider)

	_value_label = Label.new()
	_value_label.custom_minimum_size.x = 52
	_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_value_label.add_theme_color_override("font_color", COLOR_INK)
	row.add_child(_value_label)

	var hint := Label.new()
	hint.text = "0 % zeigt ein schlichtes, ruhiges Bild ohne Pigment, Papierkorn und Tusche."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(COLOR_INK, 0.7))
	column.add_child(hint)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	_buttons = buttons

	var new_game_button := Button.new()
	new_game_button.text = "Neues Spiel"
	new_game_button.pressed.connect(_show_confirm.bind(true))
	buttons.add_child(new_game_button)

	var quit_button := Button.new()
	quit_button.text = "Spiel beenden"
	quit_button.pressed.connect(_quit)
	buttons.add_child(quit_button)

	_continue_button = Button.new()
	_continue_button.text = "Weiter  [%s]" % InteractionHint.key_for("menu")
	_continue_button.pressed.connect(close)
	buttons.add_child(_continue_button)

	# Rückfrage für Neues Spiel, zuerst verborgen.
	_confirm_row = VBoxContainer.new()
	_confirm_row.add_theme_constant_override("separation", 10)
	_confirm_row.visible = false
	column.add_child(_confirm_row)
	var question := Label.new()
	question.text = "Wirklich neu beginnen? Der bisherige Stand wird beiseitegelegt, nicht gelöscht."
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.add_theme_color_override("font_color", COLOR_INK)
	_confirm_row.add_child(question)
	var confirm_buttons := HBoxContainer.new()
	confirm_buttons.alignment = BoxContainer.ALIGNMENT_END
	confirm_buttons.add_theme_constant_override("separation", 10)
	_confirm_row.add_child(confirm_buttons)
	_cancel_button = Button.new()
	_cancel_button.text = "Abbrechen"
	_cancel_button.pressed.connect(_show_confirm.bind(false))
	confirm_buttons.add_child(_cancel_button)
	var confirm_button := Button.new()
	confirm_button.text = "Ja, neu beginnen"
	confirm_button.pressed.connect(_start_new_game)
	confirm_buttons.add_child(confirm_button)
	var cancel_button: Button = _cancel_button

	for button: Button in [new_game_button, quit_button, _continue_button, cancel_button, confirm_button]:
		button.add_theme_color_override("font_color", COLOR_INK)
		button.add_theme_color_override("font_hover_color", COLOR_INK)
		button.add_theme_color_override("font_focus_color", COLOR_INK)
		button.add_theme_stylebox_override("normal", _box(COLOR_PAPER, COLOR_INK, 0, 8))
		button.add_theme_stylebox_override("hover", _box(COLOR_OCHRE, COLOR_INK, 0, 8))
		button.add_theme_stylebox_override("pressed", _box(COLOR_OCHRE, COLOR_INK, 0, 8))
		button.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), COLOR_INDIGO, 0, 8, 2))


## Zeigt die Rückfrage für Neues Spiel oder wieder die normalen Knöpfe.
func _show_confirm(show: bool) -> void:
	_buttons.visible = not show
	_confirm_row.visible = show
	if show:
		_cancel_button.grab_focus()  # sicherer Standard: Abbrechen


## Speichert über den Server und beendet das Spiel.
func _quit() -> void:
	if _settings != null:
		_settings.save_to_disk()
	if _connection != null:
		_connection.request_save()
	get_tree().quit()


## Legt den Spielstand beiseite und lädt die Szene neu: ein frisches Tal.
func _start_new_game() -> void:
	if _settings != null:
		_settings.save_to_disk()
	if _connection != null:
		_connection.request_new_game()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _box(fill: Color, border: Color, height: int = 0, padding: int = 0, border_width: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_content_margin_all(padding)
	if height > 0:
		box.content_margin_top = height * 0.5
		box.content_margin_bottom = height * 0.5
	return box
