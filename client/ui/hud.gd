class_name Hud
extends Control
## Das HUD im Skizzenbuch-Stil, aufgeteilt wie in Tuschtal:
##   oben links:  Werte (Farbe und Warnsatz aus dem Pack), darunter „Tagebuch“
##   oben rechts: „Menü“ und die Uhr („Tag 1 · 08:10 · Morgen“)
##   unten rechts: Aktionen – groß die Hauptaktion („Apfel essen“), klein
##                 daneben „Notieren“, wenn ein Moment angeboten wird
##   Mitte:       kleiner Tusche-Kreis als Fadenkreuz
##   unten Mitte: Kurzmeldungen auf einer Papierkarte
##
## Die Oberfläche lügt nie: Alle Werte kommen aus den Snapshots des Servers.
## Die Knöpfe zeigen vor allem, welche Taste was tut; anklickbar sind sie,
## wenn die Maus frei ist.

signal menu_requested
signal journal_requested

const TOAST_SECONDS: float = 2.8
const STAT_BAR_SIZE: Vector2 = Vector2(104, 14)
## Volle Länge des Zeitstrichs unter „Notieren“ (ADR-008: 8 Sekunden).
const OFFER_SECONDS: float = 8.0

var _stats: Dictionary = {}          # Bedürfnis-ID -> {"row", "label", "bar", "critical", "warning", "warned", "max"}
var _journal_button: HandButton
var _menu_button: HandButton
var _clock: Label
var _main_action: HandButton
var _focus_label: Label
var _note_box: VBoxContainer
var _note_label: Label
var _note_button: HandButton
var _note_time: ColorRect
var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = InkoraTheme.get_theme()
	_build_top_left()
	_build_top_right()
	_build_actions()
	_build_crosshair()
	_build_toast()


## Verbindet das HUD mit Begrüßung, Server und Spielerfigur.
func setup(welcome: Dictionary, connection: ServerConnection, player: FirstPersonPlayer) -> void:
	for definition: Dictionary in welcome.get("needs", []):
		_add_stat(definition)
	connection.snapshot_received.connect(_on_snapshot)
	player.focus_changed.connect(_on_focus_changed)
	_on_snapshot(welcome["snapshot"])


## Kurzmeldung unten in der Mitte, verschwindet nach `seconds`.
func toast(text: String, seconds: float = TOAST_SECONDS) -> void:
	_toast_label.text = text
	# Lange Meldungen umbrechen, kurze in einer Zeile lassen.
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_toast_label.custom_minimum_size.x = 0.0
	var max_width: float = minf(size.x * 0.84, 520.0)
	if _toast_label.get_minimum_size().x > max_width:
		_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_toast_label.custom_minimum_size.x = max_width
	_toast.visible = true
	_toast.modulate.a = 0.0
	_toast.reset_size()
	_toast.position.x = (size.x - _toast.size.x) * 0.5
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.35)
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(func() -> void: _toast.visible = false)


# --- Aktualisieren ----------------------------------------------------------

func _on_snapshot(snapshot: Dictionary) -> void:
	var needs: Dictionary = snapshot.get("needs", {})
	for id: String in needs:
		if _stats.has(id):
			_update_stat(_stats[id], float(needs[id]))
	var journal: Array = snapshot.get("journal", [])
	_journal_button.set_label("Tagebuch · %d" % journal.size())
	_clock.text = WorldClock.format_hud(float(snapshot.get("game_hours", 0.0)))
	_update_offer(snapshot.get("note_offer", {}))


func _update_stat(stat: Dictionary, value: float) -> void:
	var bar: ProgressBar = stat["bar"]
	bar.value = value
	var critical: bool = value < float(stat["critical"])
	var label: Label = stat["label"]
	label.add_theme_color_override(&"font_color", InkoraTheme.WARN if critical else InkoraTheme.INK)
	bar.add_theme_stylebox_override(&"background", stat["warn_box"] if critical else stat["normal_box"])
	# Einmal Bescheid sagen, wenn es knapp wird; wieder scharf, wenn es sich erholt hat.
	if critical and not stat["warned"]:
		stat["warned"] = true
		if not String(stat["warning"]).is_empty():
			toast(stat["warning"], 4.0)
	elif value > float(stat["critical"]) + 0.1 * float(stat["max"]):
		stat["warned"] = false


func _on_focus_changed(placement_id: String, definition: Dictionary) -> void:
	if placement_id.is_empty() or definition.is_empty():
		_main_action.visible = false
		_focus_label.visible = false
		return
	if definition.get("drink", false):
		_main_action.set_label(definition.get("name", "?"))
		_main_action.visible = true
		_focus_label.visible = false
	elif definition.get("edible", false):
		_main_action.set_label("%s essen" % definition.get("name", "?"))
		_main_action.visible = true
		_focus_label.visible = false
	else:
		_main_action.visible = false
		_focus_label.text = definition.get("name", "?")
		_focus_label.visible = true


func _update_offer(offer: Dictionary) -> void:
	_note_box.visible = not offer.is_empty()
	if offer.is_empty():
		return
	_note_label.text = offer.get("label", "")
	var share: float = clampf(float(offer.get("seconds_left", 0.0)) / OFFER_SECONDS, 0.0, 1.0)
	_note_time.custom_minimum_size.x = maxf(_note_button.size.x * share, 0.0)


# --- Aufbau -----------------------------------------------------------------

func _build_top_left() -> void:
	var column := VBoxContainer.new()
	column.name = "TopLeft"
	column.position = Vector2(14, 10)
	column.add_theme_constant_override(&"separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	var stats := VBoxContainer.new()
	stats.name = "Stats"
	stats.add_theme_constant_override(&"separation", 3)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(stats)
	_journal_button = HandButton.new("Tagebuch · 0", &"journal", &"HudButton")
	_journal_button.focus_mode = Control.FOCUS_NONE
	_journal_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_journal_button.pressed.connect(func() -> void: journal_requested.emit())
	column.add_child(_journal_button)


func _add_stat(definition: Dictionary) -> void:
	var stats: VBoxContainer = get_node("TopLeft/Stats")
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_child(row)
	var label := Label.new()
	label.theme_type_variation = &"HudText"
	label.text = definition.get("name", "?")
	label.custom_minimum_size.x = 62
	row.add_child(label)
	var bar := ProgressBar.new()
	bar.theme_type_variation = &"StatBar"
	bar.show_percentage = false
	bar.max_value = float(definition.get("max", 100.0))
	bar.custom_minimum_size = STAT_BAR_SIZE
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill: StyleBoxFlat = InkoraTheme.hand_box(Color(Color.html(definition.get("color", "#efd29b")), 0.85),
		Color(0, 0, 0, 0), 0, 0.0, 0.0, 0.5)
	bar.add_theme_stylebox_override(&"fill", fill)
	row.add_child(bar)
	var normal_box: StyleBoxFlat = InkoraTheme.hand_box(Color(InkoraTheme.CARD, 0.85), InkoraTheme.INK, 2, 0.0, 0.0, 0.5)
	var warn_box: StyleBoxFlat = InkoraTheme.hand_box(InkoraTheme.WARN_FILL, InkoraTheme.WARN_BORDER, 2, 0.0, 0.0, 0.5)
	_stats[definition["id"]] = {
		"label": label, "bar": bar, "critical": float(definition.get("critical_below", 0.0)),
		"max": float(definition.get("max", 100.0)), "warning": definition.get("warning", ""),
		"warned": false, "normal_box": normal_box, "warn_box": warn_box,
	}


func _build_top_right() -> void:
	var column := VBoxContainer.new()
	column.name = "TopRight"
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	column.add_theme_constant_override(&"separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.anchor_left = 1.0
	column.anchor_right = 1.0
	column.offset_right = -14
	column.offset_top = 10
	column.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(column)
	_menu_button = HandButton.new("Menü", &"menu", &"HudButton")
	_menu_button.focus_mode = Control.FOCUS_NONE
	_menu_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_menu_button.pressed.connect(func() -> void: menu_requested.emit())
	column.add_child(_menu_button)
	var clock_card := PanelContainer.new()
	clock_card.theme_type_variation = &"HudCard"
	clock_card.size_flags_horizontal = Control.SIZE_SHRINK_END
	clock_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(clock_card)
	_clock = Label.new()
	_clock.add_theme_font_size_override(&"font_size", 16)
	clock_card.add_child(_clock)


func _build_actions() -> void:
	var column := VBoxContainer.new()
	column.name = "Actions"
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override(&"separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.anchor_left = 1.0
	column.anchor_right = 1.0
	column.anchor_top = 1.0
	column.anchor_bottom = 1.0
	column.offset_right = -14
	column.offset_bottom = -24
	column.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(column)

	# Notieren: kleiner Nebenknopf mit dem Moment darüber und Zeitstrich darunter.
	_note_box = VBoxContainer.new()
	_note_box.add_theme_constant_override(&"separation", 3)
	_note_box.size_flags_horizontal = Control.SIZE_SHRINK_END
	_note_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_box.visible = false
	column.add_child(_note_box)
	_note_label = Label.new()
	_note_label.theme_type_variation = &"HudText"
	_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	_note_box.add_child(_note_label)
	_note_button = HandButton.new("Notieren", &"note", &"")
	_note_button.focus_mode = Control.FOCUS_NONE
	_note_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_note_box.add_child(_note_button)
	_note_time = ColorRect.new()
	_note_time.color = InkoraTheme.INDIGO
	_note_time.custom_minimum_size = Vector2(0, 2)
	_note_time.size_flags_horizontal = Control.SIZE_SHRINK_END
	_note_time.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_box.add_child(_note_time)

	# Was im Blick liegt, aber nichts zu tun bietet: nur der Name.
	_focus_label = Label.new()
	_focus_label.theme_type_variation = &"HudText"
	_focus_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	_focus_label.visible = false
	column.add_child(_focus_label)

	# Hauptaktion: großer Ocker-Knopf.
	_main_action = HandButton.new("", &"interact", &"MainButton")
	_main_action.focus_mode = Control.FOCUS_NONE
	_main_action.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_action.size_flags_horizontal = Control.SIZE_SHRINK_END
	_main_action.visible = false
	column.add_child(_main_action)


func _build_crosshair() -> void:
	var cross := HandCircle.new()
	cross.name = "Crosshair"
	cross.anchor_left = 0.5
	cross.anchor_right = 0.5
	cross.anchor_top = 0.5
	cross.anchor_bottom = 0.5
	cross.offset_left = -9
	cross.offset_right = 9
	cross.offset_top = -9
	cross.offset_bottom = 9
	add_child(cross)


func _build_toast() -> void:
	_toast = PanelContainer.new()
	_toast.theme_type_variation = &"Toast"
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	_toast.anchor_top = 1.0
	_toast.anchor_bottom = 1.0
	_toast.offset_top = -210
	_toast.offset_bottom = -170
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_toast)
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_toast.add_child(_toast_label)


## Kleiner, leicht unregelmäßiger Tusche-Kreis als Fadenkreuz.
class HandCircle:
	extends Control

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var points: PackedVector2Array = []
		for i: int in range(25):
			var angle: float = TAU * float(i) / 24.0
			# Leicht verbeult wie von Hand gezogen.
			var radius: float = 7.0 + 0.6 * sin(angle * 3.0 + 0.7) + 0.3 * cos(angle * 5.0)
			points.append(center + Vector2(cos(angle), sin(angle)) * radius)
		draw_polyline(points, Color(InkoraTheme.PAPER, 0.5), 3.2, true)
		draw_polyline(points, Color(InkoraTheme.INK, 0.65), 1.6, true)
