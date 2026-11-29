class_name PauseMenu
extends Control
## Pausenbildschirm nach dem Vorbild von Tuschtal: abgedunkelter Hintergrund,
## eine Papierkarte „Pause“ mit einer Liste breiter Knöpfe, dazu die Karten
## „Steuerung und Tipps“ und „Einstellungen“.
##
## Öffnen und Schließen mit der Aktion `menu` (Esc, Gamepad Start). Esc geht
## immer einen Schritt zurück: Tagebuch zu → Unterkarte zurück → Pause zu.
## Solange eine Karte offen ist, ist das Spiel pausiert (auch der lokale
## Server, es vergeht keine Spielzeit) und die Maus ist frei. Das gilt nur im
## Einzelspieler; im Mehrspieler darf das Menü den Server später nicht anhalten.
##
## „Neues Spiel beginnen“ braucht zwei Klicks (wie in Tuschtal) und legt den
## Spielstand beiseite, gelöscht wird nichts (ADR-010). „Speichern und
## beenden“ bittet den Server zu speichern. „Zum Titelbildschirm“ speichert
## ebenfalls und meldet sich über `title_requested`.

## Der Spieler will zurück zum Titelbildschirm (Spiel ist schon gespeichert).
signal title_requested

const CARD_WIDTH: float = 460.0
## So lange wartet „Neues Spiel beginnen“ auf den zweiten Klick.
const CONFIRM_SECONDS: float = 3.0

var _settings: ClientSettings
var _connection: ServerConnection
var _journal: JournalPanel
var _dim: ColorRect
var _pages: Dictionary = {}          # Name -> PanelContainer
var _first_focus: Dictionary = {}    # Name -> Control, das beim Öffnen den Fokus bekommt
var _slider: HSlider
var _volume_slider: HSlider
var _volume_label: Label
var _value_label: Label
var _new_game_button: HandButton
var _new_game_note: Label
var _confirm_until: float = 0.0
## Steuerungskarte wurde vom Titelbildschirm aus geöffnet: „Zurück“ führt dorthin.
var _from_title: bool = false
## Solange der Titelbildschirm zu sehen ist, öffnet Esc keine Pause.
var blocked: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Theme vor dem Aufbau setzen: Knöpfe mit Tasten-Hinweis lesen ihre Ränder beim Aufbau.
	theme = InkoraTheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim = ColorRect.new()
	_dim.color = InkoraTheme.DIM
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.visible = false
	add_child(_dim)
	_build_main()
	_build_help()
	_build_settings()


## Verbindet das Menü mit Einstellungen, Server und Tagebuch.
func setup(settings: ClientSettings, connection: ServerConnection, journal: JournalPanel = null) -> void:
	_settings = settings
	_connection = connection
	_journal = journal
	_slider.set_value_no_signal(roundf(settings.watercolor_strength * 100.0))
	_update_value_label()
	_volume_slider.set_value_no_signal(roundf(settings.volume * 100.0))
	_volume_label.text = "%d %%" % roundi(_volume_slider.value)


func is_open() -> bool:
	return _dim.visible


func open() -> void:
	_show_page(&"main")
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Steuerungskarte über dem Titelbildschirm (das Spiel ist dort schon pausiert).
func open_help() -> void:
	_from_title = true
	_show_page(&"help")


## „Zurück“ in der Steuerungskarte: zur Pause oder, vom Titel aus, zum Titel.
func _back_from_help() -> void:
	if _from_title:
		_from_title = false
		_show_page(&"")
	else:
		_show_page(&"main")


func close() -> void:
	_show_page(&"")
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _settings != null:
		_settings.save_to_disk()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("menu"):
		return
	if blocked and not is_open():
		return
	get_viewport().set_input_as_handled()
	if not is_open():
		if _journal != null and _journal.is_open():
			_journal.toggle()   # erst das Tagebuch schließen
		else:
			open()
	elif _from_title:
		_back_from_help()
	elif not (_pages[&"main"] as Control).visible:
		_show_page(&"main")      # aus einer Unterkarte zurück
	else:
		close()


func _process(_delta: float) -> void:
	# Zweiter Klick auf „Neues Spiel“ verpasst: wieder zurücksetzen.
	if _confirm_until > 0.0 and Time.get_ticks_msec() / 1000.0 > _confirm_until:
		_disarm_new_game()


func _show_page(page: StringName) -> void:
	_dim.visible = page != &""
	for name: StringName in _pages:
		(_pages[name] as Control).visible = name == page
	if page == &"main":
		_disarm_new_game()
	if _pages.has(page):
		_fit_to_window(_pages[page])
	if _first_focus.has(page):
		(_first_focus[page] as Control).grab_focus()


# --- Aktionen ---------------------------------------------------------------

func _on_new_game_pressed() -> void:
	if _confirm_until > 0.0:
		_start_new_game()
		return
	_confirm_until = Time.get_ticks_msec() / 1000.0 + CONFIRM_SECONDS
	_new_game_button.set_label("Wirklich? Nochmal drücken")
	_new_game_note.visible = true
	_fit_to_window.call_deferred(_pages[&"main"])


func _disarm_new_game() -> void:
	_confirm_until = 0.0
	if _new_game_button != null:
		_new_game_button.set_label("Neues Spiel beginnen")
		_new_game_note.visible = false
		if (_pages[&"main"] as Control).visible:
			_fit_to_window.call_deferred(_pages[&"main"])


## Speichert und kehrt zum Titelbildschirm zurück.
func _to_title() -> void:
	if _connection != null:
		_connection.request_save()
	close()
	title_requested.emit()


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


func _on_slider_changed(value: float) -> void:
	if _settings != null:
		_settings.set_watercolor_strength(value / 100.0)
	_update_value_label()


func _on_volume_changed(value: float) -> void:
	if _settings != null:
		_settings.set_volume(value / 100.0)
	_volume_label.text = "%d %%" % roundi(value)


func _update_value_label() -> void:
	_value_label.text = "%d %%" % roundi(_slider.value)


# --- Aufbau -----------------------------------------------------------------

## Leere Karte mit Überschrift. Gibt die Spalte zurück, in die der Inhalt kommt.
func _new_page(page: StringName, title: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.visible = false
	add_child(card)
	_pages[page] = card
	# Hohe Karten scrollen, statt aus dem Fenster zu ragen.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var heading := Label.new()
	heading.theme_type_variation = &"Title"
	heading.text = title
	column.add_child(heading)
	return column


func _wide_button(parent: Control, label: String, action: StringName = &"", variation: StringName = &"") -> HandButton:
	var button := HandButton.new(label, action, variation)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT if variation == &"" else HORIZONTAL_ALIGNMENT_CENTER
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	return button


func _build_main() -> void:
	var column: VBoxContainer = _new_page(&"main", "Pause")
	var resume: HandButton = _wide_button(column, "Weiterspielen", &"menu", &"MainButton")
	resume.pressed.connect(close)
	_first_focus[&"main"] = resume
	_wide_button(column, "Steuerung und Tipps").pressed.connect(_show_page.bind(&"help"))
	_wide_button(column, "Einstellungen").pressed.connect(_show_page.bind(&"settings"))
	_new_game_button = _wide_button(column, "Neues Spiel beginnen")
	_new_game_button.pressed.connect(_on_new_game_pressed)
	_new_game_note = Label.new()
	_new_game_note.theme_type_variation = &"Sub"
	_new_game_note.text = "Der bisherige Stand wird beiseitegelegt, nicht gelöscht."
	_new_game_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_new_game_note.visible = false
	column.add_child(_new_game_note)
	_wide_button(column, "Zum Titelbildschirm").pressed.connect(_to_title)
	_wide_button(column, "Speichern und beenden").pressed.connect(_quit)


func _build_help() -> void:
	var column: VBoxContainer = _new_page(&"help", "Steuerung")
	var keys := func(actions: Array) -> String:
		return " ".join(actions.map(func(a: StringName) -> String: return InputHints.key_for(a)))
	_add_rows(column, [
		[keys.call([&"move_forward", &"move_left", &"move_back", &"move_right"]), "laufen, mit %s rennen" % InputHints.key_for(&"sprint")],
		["Maus", "umsehen (Pfeiltasten gehen auch)"],
		[InputHints.key_for(&"interact"), "Aktion, wenn unten rechts ein Knopf erscheint"],
		[InputHints.key_for(&"note"), "notieren, solange „Notieren“ angeboten wird"],
		[InputHints.key_for(&"journal"), "Tagebuch öffnen und schließen"],
		[InputHints.key_for(&"jump"), "springen"],
		[InputHints.key_for(&"menu"), "Menü, in Fenstern einen Schritt zurück"],
	])
	var tips := Label.new()
	tips.theme_type_variation = &"Heading"
	tips.text = "Tipps"
	column.add_child(tips)
	_add_rows(column, [
		["Werte", "Oben links siehst du, wie es dir geht. Sie sinken mit der Zeit."],
		["Tagebuch", "Was du notierst, bleibt. Was du nicht notierst, kann sich verändern."],
		["Erinnern", "Am notierten Ort wird die Tinte wieder frisch."],
	])
	var back: HandButton = _wide_button(column, "Zurück", &"menu", &"MainButton")
	back.pressed.connect(_back_from_help)
	_first_focus[&"help"] = back


func _build_settings() -> void:
	var column: VBoxContainer = _new_page(&"settings", "Einstellungen")
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	column.add_child(row)
	var label := Label.new()
	label.text = "Stil-Stärke"
	row.add_child(label)
	_slider = HSlider.new()
	_slider.min_value = 0.0
	_slider.max_value = 100.0
	_slider.step = 5.0
	_slider.value = 100.0
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.value_changed.connect(_on_slider_changed)
	row.add_child(_slider)
	_value_label = Label.new()
	_value_label.theme_type_variation = &"Count"
	_value_label.custom_minimum_size.x = 64
	_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_value_label)
	var hint := Label.new()
	hint.theme_type_variation = &"Sub"
	hint.text = "0 % zeigt ein schlichtes, ruhiges Bild ohne Pigment, Papierkorn, Tusche und Vignette."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)
	# Lautstärke (ADR-014)
	var volume_row := HBoxContainer.new()
	volume_row.add_theme_constant_override(&"separation", 12)
	column.add_child(volume_row)
	var volume_label := Label.new()
	volume_label.text = "Lautstärke"
	volume_row.add_child(volume_label)
	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 100.0
	_volume_slider.step = 5.0
	_volume_slider.value = 80.0
	_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume_slider.value_changed.connect(_on_volume_changed)
	volume_row.add_child(_volume_slider)
	_volume_label = Label.new()
	_volume_label.theme_type_variation = &"Count"
	_volume_label.custom_minimum_size.x = 64
	_volume_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	volume_row.add_child(_volume_label)
	# Beide Beschriftungen gleich breit, damit die Regler bündig stehen.
	label.custom_minimum_size.x = 130
	volume_label.custom_minimum_size.x = 130
	_first_focus[&"settings"] = _slider
	var back: HandButton = _wide_button(column, "Zurück", &"menu", &"MainButton")
	back.pressed.connect(_show_page.bind(&"main"))


## Karte höchstens so hoch wie das Fenster (abzüglich Rand), sonst scrollen.
func _fit_to_window(card: PanelContainer) -> void:
	var scroll: ScrollContainer = card.get_child(0)
	var content: Control = scroll.get_child(0)
	var margins: float = card.get_theme_stylebox(&"panel").get_minimum_size().y
	var room: float = get_viewport_rect().size.y - 48.0 - margins
	var wanted: float = content.get_combined_minimum_size().y
	scroll.custom_minimum_size = Vector2(content.get_combined_minimum_size().x, minf(wanted, room))
	card.reset_size()
	card.position = (get_viewport_rect().size - card.size) * 0.5


## Zeilen wie die Definitionsliste in Tuschtal: links Indigo-Caveat, rechts Text.
func _add_rows(column: VBoxContainer, rows: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 14)
	grid.add_theme_constant_override(&"v_separation", 2)
	column.add_child(grid)
	for row: Array in rows:
		var key := Label.new()
		key.theme_type_variation = &"Count"
		key.text = row[0]
		key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		grid.add_child(key)
		var text := Label.new()
		text.text = row[1]
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = CARD_WIDTH - 150.0
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(text)
