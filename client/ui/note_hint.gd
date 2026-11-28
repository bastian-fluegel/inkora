class_name NoteHint
extends Control
## Zeigt an, dass gerade ein Moment notiert werden kann (ADR-008):
## „[N] Notieren – Apfel · bei der Senke“ mit einem Strich, der die
## verbleibende Zeit zeigt. Die Werte kommen aus dem Snapshot.

const COLOR_PAPER: Color = Color("efe6d2")
const COLOR_INK: Color = Color("2b2622")
const COLOR_INDIGO: Color = Color("3f5f8a")
## Volle Länge des Zeitstrichs entspricht dieser Dauer.
const FULL_SECONDS: float = 8.0

var _box: PanelContainer
var _label: Label
var _time_bar: ColorRect


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_box = PanelContainer.new()
	_box.visible = false
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(COLOR_PAPER, 0.92)
	paper.border_color = COLOR_INK
	paper.set_border_width_all(1)
	paper.content_margin_left = 14
	paper.content_margin_right = 14
	paper.content_margin_top = 8
	paper.content_margin_bottom = 8
	_box.add_theme_stylebox_override("panel", paper)
	add_child(_box)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_box.add_child(column)

	_label = Label.new()
	_label.add_theme_color_override("font_color", COLOR_INK)
	column.add_child(_label)

	_time_bar = ColorRect.new()
	_time_bar.color = COLOR_INDIGO
	_time_bar.custom_minimum_size = Vector2(0, 2)
	_time_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(_time_bar)


func setup(connection: ServerConnection) -> void:
	connection.snapshot_received.connect(_on_snapshot_received)


func _on_snapshot_received(snapshot: Dictionary) -> void:
	var offer: Dictionary = snapshot.get("note_offer", {})
	if offer.is_empty():
		_box.visible = false
		return
	_label.text = "[%s] Notieren – %s" % [InteractionHint.key_for("note"), offer["label"]]
	_box.visible = true
	_box.reset_size()
	_box.position = Vector2(size.x * 0.5 - _box.size.x * 0.5, size.y - 130.0)
	var share: float = clampf(float(offer["seconds_left"]) / FULL_SECONDS, 0.0, 1.0)
	_time_bar.custom_minimum_size.x = _label.size.x * share
