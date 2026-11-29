class_name InputHints
extends RefCounted
## Liest aus der Input Map, welche Taste zu einer Aktion gehört (Regel 8).
## So stimmen alle Hinweise auch nach dem Umbelegen.


## Name der ersten Tastaturbelegung einer Aktion im aktuellen Tastaturlayout,
## z. B. „E“ oder „Escape“. "?" wenn keine Taste belegt ist.
static func key_for(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event: InputEventKey = event
			var keycode: Key = key_event.keycode
			if key_event.physical_keycode != KEY_NONE:
				keycode = DisplayServer.keyboard_get_keycode_from_physical(key_event.physical_keycode)
			return _short(OS.get_keycode_string(keycode))
	return "?"


## Kürzere deutsche Namen für lange Tasten.
static func _short(name: String) -> String:
	match name:
		"Escape":
			return "Esc"
		"Space":
			return "Leertaste"
		"Shift":
			return "Umschalt"
	return name
