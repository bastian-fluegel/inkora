class_name HandButton
extends Button
## Knopf im Skizzenbuch-Stil mit optionalem Tasten-Hinweis rechts im Knopf,
## wie die `<kbd>`-Kästchen in Tuschtal. Die Taste kommt aus der Input Map.

## Aktion, deren Taste rechts angezeigt wird (leer = kein Hinweis).
var key_action: StringName = &""

var _cap: Label


func _init(label: String = "", action: StringName = &"", variation: StringName = &"") -> void:
	text = label
	key_action = action
	theme_type_variation = variation


func _ready() -> void:
	if key_action != &"":
		_cap = Label.new()
		_cap.theme_type_variation = &"KeyCap"
		_cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_cap)
		_refresh_cap()


## Setzt Beschriftung und Taste neu.
func set_label(label: String) -> void:
	text = label
	_refresh_cap()


func _refresh_cap() -> void:
	if _cap == null:
		return
	_cap.text = InputHints.key_for(key_action)
	var cap_size: Vector2 = _cap.get_combined_minimum_size()
	# Platz rechts im Knopf freihalten, dann das Kästchen dort hineinsetzen.
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		remove_theme_stylebox_override(state)
		var box: StyleBox = get_theme_stylebox(state).duplicate()
		var right_margin: float = box.content_margin_right
		box.content_margin_right = right_margin + cap_size.x + 8.0
		add_theme_stylebox_override(state, box)
	var inset: float = get_theme_stylebox(&"normal").content_margin_right - cap_size.x - 8.0
	_cap.anchor_left = 1.0
	_cap.anchor_right = 1.0
	_cap.anchor_top = 0.5
	_cap.anchor_bottom = 0.5
	_cap.offset_right = -inset
	_cap.offset_left = -inset - cap_size.x
	_cap.offset_top = -cap_size.y * 0.5
	_cap.offset_bottom = cap_size.y * 0.5
	update_minimum_size()
