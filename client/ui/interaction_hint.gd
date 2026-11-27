class_name InteractionHint
extends Control
## Fadenkreuz in der Bildmitte und darunter, was die Aktion `interact` tut.
##
## Die Taste wird aus der Input Map gelesen, nicht fest eingetragen. So
## stimmt der Hinweis auch nach dem Umbelegen (Regel 8).

const COLOR_PAPER: Color = Color("efe6d2")
const COLOR_INK: Color = Color("2b2622")
const DOT_RADIUS: float = 2.5

var _label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.set_anchors_preset(Control.PRESET_CENTER)
	_label.add_theme_color_override("font_color", COLOR_INK)
	_label.add_theme_color_override("font_outline_color", COLOR_PAPER)
	_label.add_theme_constant_override("outline_size", 6)
	_label.visible = false
	add_child(_label)


## Mit FirstPersonPlayer.focus_changed verbinden.
func show_focus(placement_id: String, definition: Dictionary) -> void:
	if placement_id.is_empty() or definition.is_empty():
		_label.visible = false
		return
	var item_name: String = definition.get("name", "?")
	if definition.get("edible", false):
		_label.text = "[%s] %s essen" % [_key_for("interact"), item_name]
	else:
		_label.text = item_name
	_label.visible = true
	_label.reset_size()
	_label.position = Vector2(size.x * 0.5 - _label.size.x * 0.5, size.y * 0.5 + 18.0)


func _draw() -> void:
	draw_circle(size * 0.5, DOT_RADIUS + 1.0, COLOR_PAPER)
	draw_circle(size * 0.5, DOT_RADIUS, COLOR_INK)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


## Name der ersten Tastaturbelegung einer Aktion, im aktuellen Tastaturlayout.
static func _key_for(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event: InputEventKey = event
			var keycode: Key = key_event.keycode
			if key_event.physical_keycode != KEY_NONE:
				keycode = DisplayServer.keyboard_get_keycode_from_physical(key_event.physical_keycode)
			return OS.get_keycode_string(keycode)
	return "?"
