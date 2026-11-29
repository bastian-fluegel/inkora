class_name ClientSettings
extends RefCounted
## Einstellungen des Spielers auf diesem Rechner (nur Darstellung, nie Wahrheit).
##
## Liegen in `user://settings.cfg`. Fehlt die Datei oder ist ein Wert kaputt,
## gelten die Standardwerte. Keine Geheimnisse hier (Regel 10).

const DEFAULT_PATH: String = "user://settings.cfg"
const SECTION_STYLE: String = "style"
const KEY_WATERCOLOR: String = "watercolor_strength"
const SECTION_AUDIO: String = "audio"
const KEY_VOLUME: String = "volume"
## Name der globalen Shader-Variable (project.godot → [shader_globals]).
const SHADER_GLOBAL_WATERCOLOR: StringName = &"watercolor_strength"

## Stärke des Aquarell-Stils, 0 (schlicht) bis 1 (voll).
var watercolor_strength: float = 1.0
## Lautstärke aller Geräusche, 0 (still) bis 1 (voll), ADR-014.
var volume: float = 0.8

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
	var loudness: Variant = file.get_value(SECTION_AUDIO, KEY_VOLUME, volume)
	if (loudness is float or loudness is int) and is_finite(float(loudness)):
		volume = clampf(float(loudness), 0.0, 1.0)


## Schreibt die Datei. Gibt den Godot-Fehlercode zurück (OK bei Erfolg).
func save_to_disk() -> Error:
	var file := ConfigFile.new()
	file.load(_path)  # andere Abschnitte behalten, falls es sie schon gibt
	file.set_value(SECTION_STYLE, KEY_WATERCOLOR, watercolor_strength)
	file.set_value(SECTION_AUDIO, KEY_VOLUME, volume)
	return file.save(_path)


## Setzt die Stärke (wird auf 0–1 begrenzt) und wendet sie sofort an.
func set_watercolor_strength(value: float) -> void:
	watercolor_strength = clampf(value, 0.0, 1.0)
	apply()


## Setzt die Lautstärke (wird auf 0–1 begrenzt) und wendet sie sofort an.
func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	apply()


## Überträgt die Einstellungen auf Darstellung und Ton.
func apply() -> void:
	RenderingServer.global_shader_parameter_set(SHADER_GLOBAL_WATERCOLOR, watercolor_strength)
	var master: int = AudioServer.get_bus_index(&"Master")
	AudioServer.set_bus_mute(master, volume <= 0.0)
	AudioServer.set_bus_volume_db(master, linear_to_db(maxf(volume, 0.0001)))
