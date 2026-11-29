class_name JournalPanel
extends Control
## Das Tagebuch des Spielers als Papierseite (ADR-007). Öffnen und Schließen
## mit der Aktion `journal`.
##
## Die Einträge kommen aus dem Snapshot. Die Deckkraft folgt dem Tintenstand
## aus dem Server; ist die Tinte bei 0, steht dort „verblasst“ statt des Textes.
## Die Oberfläche zeigt also, was ist, und erfindet nichts dazu.
## Neue und aufgefrischte Einträge meldet ein kurzer Hinweis am unteren Rand.

const COLOR_PAPER: Color = Color("efe6d2")
const COLOR_INK: Color = Color("2b2622")
const COLOR_INDIGO: Color = Color("3f5f8a")
## Kaum noch Tinte ist trotzdem noch ein wenig zu sehen.
const MIN_ALPHA: float = 0.15
const TOAST_SECONDS: float = 3.0
const NOTICE_SECONDS: float = 12.0
## Ab so viel Zunahme der Tinte gilt ein Eintrag als aufgefrischt.
const REFRESH_NOTICE: float = 0.01

var _page: PanelContainer
var _list: VBoxContainer
var _empty_label: Label
var _toast: Label
var _toast_left: float = 0.0
var _rows: Dictionary = {}  # Eintrags-ID -> {"text": Label, "date": Label, "body": String}
var _known_count: int = -1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_page()
	_build_toast()


## Mit der Verbindung verbinden; Einträge kommen über die Snapshots.
func setup(connection: ServerConnection) -> void:
	connection.snapshot_received.connect(_on_snapshot_received)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("journal"):
		_page.visible = not _page.visible
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		_toast.visible = _toast_left > 0.0


func is_open() -> bool:
	return _page.visible


func _on_snapshot_received(snapshot: Dictionary) -> void:
	var entries: Array = snapshot.get("journal", [])
	if _known_count >= 0 and entries.size() > _known_count:
		_show_toast("Ins Tagebuch geschrieben  [%s]" % InteractionHint.key_for("journal"))
	_known_count = entries.size()
	for entry: Dictionary in entries:
		if not _rows.has(entry["id"]):
			_add_row(entry)
		elif float(entry["ink"]) > float(_rows[entry["id"]]["ink"]) + REFRESH_NOTICE:
			# Der Server hat die Tinte aufgefrischt: Besuch am Ort (ADR-008).
			var place: String = entry.get("place", "")
			_show_toast("Erinnerung aufgefrischt" + (" · " + place if not place.is_empty() else ""))
		_update_row(entry)
	_empty_label.visible = entries.is_empty()


## Längere Meldung am unteren Rand, z. B. wenn ein Spielstand nicht geladen werden konnte.
func show_notice(text: String) -> void:
	_show_toast(text)
	_toast_left = NOTICE_SECONDS


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast_left = TOAST_SECONDS
	_toast.visible = true


func _add_row(entry: Dictionary) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)

	var date := Label.new()
	date.text = WorldClock.format(entry["written_at"])
	if not String(entry.get("place", "")).is_empty():
		date.text += " · " + String(entry["place"])
	date.add_theme_color_override("font_color", COLOR_INDIGO)
	date.add_theme_font_size_override("font_size", 13)
	row.add_child(date)

	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_color_override("font_color", COLOR_INK)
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
	_page.visible = false
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.anchor_left = 1.0
	_page.anchor_right = 1.0
	_page.anchor_bottom = 1.0
	_page.offset_left = -440.0
	_page.offset_right = -24.0
	_page.offset_top = 24.0
	_page.offset_bottom = -24.0
	var paper := StyleBoxFlat.new()
	paper.bg_color = COLOR_PAPER
	paper.border_color = COLOR_INK
	paper.set_border_width_all(1)
	paper.set_content_margin_all(22)
	_page.add_theme_stylebox_override("panel", paper)
	add_child(_page)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_page.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 16)
	scroll.add_child(_list)

	var title := Label.new()
	title.text = "Tagebuch"
	title.add_theme_color_override("font_color", COLOR_INK)
	title.add_theme_font_size_override("font_size", 24)
	_list.add_child(title)

	_empty_label = Label.new()
	_empty_label.text = "Noch nichts notiert."
	_empty_label.add_theme_color_override("font_color", Color(COLOR_INK, 0.6))
	_list.add_child(_empty_label)


func _build_toast() -> void:
	_toast = Label.new()
	_toast.visible = false
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.anchor_top = 1.0
	_toast.anchor_bottom = 1.0
	_toast.offset_left = -360.0
	_toast.offset_right = 360.0
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast.offset_top = -64.0
	_toast.offset_bottom = -36.0
	_toast.add_theme_color_override("font_color", COLOR_INK)
	_toast.add_theme_color_override("font_outline_color", COLOR_PAPER)
	_toast.add_theme_constant_override("outline_size", 6)
	add_child(_toast)
