class_name ClientSettings
extends RefCounted
## Einstellungen des Spielers auf diesem Rechner (nur Darstellung, nie Wahrheit).
##
## Liegen in `user://settings.cfg`. Fehlt die Datei oder ist ein Wert kaputt,
## gelten die Standardwerte. Keine Geheimnisse hier (Regel 10).

const DEFAULT_PATH: String = "user://settings.cfg"
const SECTION_STYLE: String = "style"
const KEY_WATERCOLOR: String = "watercolor_strength"
## Name der globalen Shader-Variable (project.godot → [shader_globals]).
const SHADER_GLOBAL_WATERCOLOR: StringName = &"watercolor_strength"

## Stärke des Aquarell-Stils, 0 (schlicht) bis 1 (voll).
var watercolor_strength: float = 1.0

var _path: String


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path


## Liest die Datei. Fehlende oder ungültige Werte bleiben beim Standard.
func load_from_disk() -> void:
	var file := ConfigFile.new()
	if file.load(_path) != OK:
		return
	var value: Variant = file.get_value(SECTION_STYLE, KEY_WATERCOLOR, watercolor_strength)
	if (value is float or value is int) and is_finite(float(value)):
		watercolor_strength = clampf(float(value), 0.0, 1.0)


## Schreibt die Datei. Gibt den Godot-Fehlercode zurück (OK bei Erfolg).
func save_to_disk() -> Error:
	var file := ConfigFile.new()
	file.load(_path)  # andere Abschnitte behalten, falls es sie schon gibt
	file.set_value(SECTION_STYLE, KEY_WATERCOLOR, watercolor_strength)
	return file.save(_path)


## Setzt die Stärke (wird auf 0–1 begrenzt) und wendet sie sofort an.
func set_watercolor_strength(value: float) -> void:
	watercolor_strength = clampf(value, 0.0, 1.0)
	apply()


## Überträgt die Einstellungen auf die Darstellung.
func apply() -> void:
	RenderingServer.global_shader_parameter_set(SHADER_GLOBAL_WATERCOLOR, watercolor_strength)
