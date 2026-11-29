class_name JournalPanel
extends Control
## Das Tagebuch des Spielers als Papierseite (ADR-007). Öffnen und Schließen
## mit der Aktion `journal`.
##
## Die Einträge kommen aus dem Snapshot. Die Deckkraft folgt dem Tintenstand
## aus dem Server; ist die Tinte bei 0, steht dort „verblasst“ statt des Textes.
## Die Oberfläche zeigt also, was ist, und erfindet nichts dazu.
## Neue und aufgefrischte Einträge meldet es über das Signal `message`; das
## HUD zeigt die Kurzmeldung an.

## Eine Kurzmeldung fürs HUD.
signal message(text: String, seconds: float)

## Kaum noch Tinte ist trotzdem noch ein wenig zu sehen.
const MIN_ALPHA: float = 0.15
## Ab so viel Zunahme der Tinte gilt ein Eintrag als aufgefrischt.
const REFRESH_NOTICE: float = 0.01

var _page: PanelContainer
var _list: VBoxContainer
var _empty_label: Label
var _rows: Dictionary = {}  # Eintrags-ID -> {"text": Label, "date": Label, "body": String}
var _known_count: int = -1


func _ready() -> void:
	theme = InkoraTheme.get_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_page()


## Mit der Verbindung verbinden; Einträge kommen über die Snapshots.
func setup(connection: ServerConnection) -> void:
	connection.snapshot_received.connect(_on_snapshot_received)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("journal"):
		toggle()
		get_viewport().set_input_as_handled()


## Öffnet oder schließt die Seite.
func toggle() -> void:
	_page.visible = not _page.visible


func is_open() -> bool:
	return _page.visible


func _on_snapshot_received(snapshot: Dictionary) -> void:
	var entries: Array = snapshot.get("journal", [])
	if _known_count >= 0 and entries.size() > _known_count:
		message.emit("Ins Tagebuch geschrieben", 2.8)
	_known_count = entries.size()
	for entry: Dictionary in entries:
		if not _rows.has(entry["id"]):
			_add_row(entry)
		elif float(entry["ink"]) > float(_rows[entry["id"]]["ink"]) + REFRESH_NOTICE:
			# Der Server hat die Tinte aufgefrischt: Besuch am Ort (ADR-008).
			var place: String = entry.get("place", "")
			message.emit("Erinnerung aufgefrischt" + (" · " + place if not place.is_empty() else ""), 2.8)
		_update_row(entry)
	_empty_label.visible = entries.is_empty()


func _add_row(entry: Dictionary) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)

	var date := Label.new()
	date.text = WorldClock.format(entry["written_at"])
	if not String(entry.get("place", "")).is_empty():
		date.text += " · " + String(entry["place"])
	date.theme_type_variation = &"Sub"
	date.add_theme_color_override("font_color", InkoraTheme.INDIGO)
	row.add_child(date)

	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(text)

	# Neueste oben: direkt unter der Überschrift einfügen.
	_list.add_child(row)
	_list.move_child(row, 1)
	_rows[entry["id"]] = {"text": text, "date": date, "body": entry["text"], "ink": float(entry["ink"])}


func _update_row(entry: Dictionary) -> void:
	var row: Dictionary = _rows[entry["id"]]
	var ink: float = entry["ink"]
	row["ink"] = ink
	var text: Label = row["text"]
	var date: Label = row["date"]
	if ink <= 0.0:
		text.text = "– verblasst –"
		text.modulate.a = MIN_ALPHA
	else:
		text.text = row["body"]
		text.modulate.a = lerpf(MIN_ALPHA, 1.0, ink)
	date.modulate.a = text.modulate.a


func _build_page() -> void:
	_page = PanelContainer.new()
	_page.theme_type_variation = &"Card"
	_page.visible = false
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.anchor_left = 1.0
	_page.anchor_right = 1.0
	_page.anchor_bottom = 1.0
	_page.offset_left = -460.0
	_page.offset_right = -14.0
	_page.offset_top = 104.0
	_page.offset_bottom = -24.0
	add_child(_page)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_page.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.theme_type_variation = &"Title"
	title.text = "Tagebuch"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_hint := Label.new()
	close_hint.theme_type_variation = &"KeyCap"
	close_hint.text = InputHints.key_for(&"journal")
	close_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(close_hint)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 14)
	scroll.add_child(_list)

	# Platzhalter oben, damit neue Einträge an Position 1 eingefügt werden können.
	_list.add_child(Control.new())

	_empty_label = Label.new()
	_empty_label.theme_type_variation = &"Sub"
	_empty_label.text = "Noch nichts notiert. Wenn unten rechts „Notieren“ erscheint, kannst du einen Moment festhalten."
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(_empty_label)
