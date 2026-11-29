class_name SaveGame
extends RefCounted
## Spielstand lesen und schreiben (ADR-010). Nur der Server benutzt das.
##
## Format: JSON. Schreiben geht über eine temporäre Datei, damit ein Absturz
## mitten im Schreiben den alten Stand nicht zerstört. Kaputte oder zu neue
## Dateien werden nie überschrieben, sondern beiseitegelegt.

const FORMAT_VERSION: int = 1
const DEFAULT_PATH: String = "user://saves/default.json"
## Name des einzigen Spielerprofils im Einzelspieler.
const LOCAL_PROFILE: String = "local"


## Schreibt `data` sicher nach `path`. Gibt OK oder einen Fehlercode zurück.
static func write_atomic(path: String, data: Dictionary) -> Error:
	var directory: String = path.get_base_dir()
	if not DirAccess.dir_exists_absolute(directory):
		var made: Error = DirAccess.make_dir_recursive_absolute(directory)
		if made != OK:
			return made
	var temporary: String = path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	# Alten Stand erst beiseitelegen, dann den neuen an seine Stelle setzen.
	var backup: String = path + ".bak"
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(backup):
			DirAccess.remove_absolute(backup)
		var moved: Error = DirAccess.rename_absolute(path, backup)
		if moved != OK:
			return moved
	var placed: Error = DirAccess.rename_absolute(temporary, path)
	if placed != OK:
		DirAccess.rename_absolute(backup, path)  # alten Stand zurückholen
		return placed
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	return OK


## Liest einen Spielstand. Ergebnis:
## {"status": "missing" | "ok" | "broken" | "too_new", "data": Dictionary, "message": String}
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"status": "missing", "data": {}, "message": ""}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {"status": "broken", "data": {}, "message": "Der Spielstand ist beschädigt und konnte nicht gelesen werden."}
	var data: Dictionary = json.data
	var version: Variant = data.get("format_version")
	if not (version is float or version is int):
		return {"status": "broken", "data": {}, "message": "Der Spielstand hat kein gültiges Format."}
	if int(version) > FORMAT_VERSION:
		return {"status": "too_new", "data": {}, "message":
			"Der Spielstand stammt aus einer neueren Version des Spiels (Format %d, dieses Spiel kennt %d)." % [int(version), FORMAT_VERSION]}
	return {"status": "ok", "data": data, "message": ""}


## Verschiebt eine Datei beiseite (z. B. „broken“ oder „old“) und gibt den
## neuen Pfad zurück, oder "" wenn es nichts zu verschieben gab.
static func set_aside(path: String, reason: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-")
	var target: String = "%s.%s-%s" % [path, reason, stamp]
	if DirAccess.rename_absolute(path, target) != OK:
		return ""
	return target


# --- Umwandlung für JSON ----------------------------------------------------

static func vec3_to_list(value: Vector3) -> Array:
	return [value.x, value.y, value.z]


## Liste [x, y, z] zurück in einen Vector3; bei Unsinn der Ersatzwert.
static func list_to_vec3(value: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if not value is Array or (value as Array).size() != 3:
		return fallback
	var list: Array = value
	for part: Variant in list:
		if not (part is float or part is int) or not is_finite(float(part)):
			return fallback
	return Vector3(float(list[0]), float(list[1]), float(list[2]))


static func number(value: Variant, fallback: float) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return float(value)
	return fallback
