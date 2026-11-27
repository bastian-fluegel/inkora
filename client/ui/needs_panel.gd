class_name NeedsPanel
extends PanelContainer
## Zeigt die Bedürfnisse des Spielers: Name, Balken und Zahl.
##
## Die Oberfläche lügt nie: Sie zeigt genau den Wert aus dem letzten
## Snapshot des Servers, ohne Glättung oder Verzerrung. Unter der
## kritischen Schwelle färbt sich der Balken Indigo.

const COLOR_PAPER: Color = Color("efe6d2")
const COLOR_INK: Color = Color("2b2622")
const COLOR_OCHRE: Color = Color("efd29b")
const COLOR_INDIGO: Color = Color("3f5f8a")

var _rows: Dictionary = {}  # Bedürfnis-ID -> {"bar", "value", "max", "critical"}
var _fill_normal: StyleBoxFlat
var _fill_critical: StyleBoxFlat


## Baut eine Zeile pro Bedürfnis. `definitions` kommt aus der Begrüßung,
## Snapshots kommen über `connection`.
func setup(definitions: Array, connection: ServerConnection) -> void:
	_fill_normal = _box(COLOR_OCHRE, COLOR_INK)
	_fill_critical = _box(COLOR_INDIGO, COLOR_INK)
	add_theme_stylebox_override("panel", _box(Color(COLOR_PAPER, 0.85), Color(COLOR_INK, 0.0), 10))

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	add_child(list)
	for definition: Dictionary in definitions:
		list.add_child(_build_row(definition))
	visible = not definitions.is_empty()
	connection.snapshot_received.connect(_on_snapshot_received)


func _build_row(definition: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)

	var name_label := Label.new()
	name_label.text = definition["name"]
	name_label.custom_minimum_size.x = 90
	name_label.add_theme_color_override("font_color", COLOR_INK)
	row.add_child(name_label)

	var bar := ProgressBar.new()
	bar.max_value = definition["max"]
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(160, 14)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", _box(COLOR_PAPER, COLOR_INK))
	bar.add_theme_stylebox_override("fill", _fill_normal)
	row.add_child(bar)

	var value_label := Label.new()
	value_label.custom_minimum_size.x = 70
	value_label.add_theme_color_override("font_color", COLOR_INK)
	row.add_child(value_label)

	_rows[definition["id"]] = {
		"bar": bar,
		"value": value_label,
		"max": float(definition["max"]),
		"critical": float(definition["critical_below"]),
	}
	return row


func _on_snapshot_received(snapshot: Dictionary) -> void:
	var needs: Dictionary = snapshot.get("needs", {})
	for id: String in needs:
		if not _rows.has(id):
			continue
		var row: Dictionary = _rows[id]
		var value: float = needs[id]
		var bar: ProgressBar = row["bar"]
		bar.value = value
		bar.add_theme_stylebox_override("fill", _fill_critical if value < row["critical"] else _fill_normal)
		(row["value"] as Label).text = "%d / %d" % [floori(value), roundi(row["max"])]


func _box(fill: Color, border: Color, padding: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1 if border.a > 0.0 else 0)
	box.set_content_margin_all(padding)
	return box
