class_name PackLoader
extends RefCounted
## Lädt Packs (Spiel-Addons) aus einem Ordner in die Registry (ADR-001, ADR-005).
##
## Jedes Unterverzeichnis mit einer `addon.json` ist ein Pack. Ein Pack wird
## ganz oder gar nicht geladen: Ist eine Definition ungültig, kommt nichts
## aus diesem Pack in die Registry. Fehler stürzen das Spiel nie ab, sie
## landen im Bericht.


## Ergebnis eines Ladevorgangs.
class Report:
	extends RefCounted
	## IDs der geladenen Packs, in Ladereihenfolge.
	var loaded: PackedStringArray = []
	## Abgelehnte Packs mit Grund, für Spieler und Addon-Autoren lesbar.
	var errors: PackedStringArray = []
	## Hinweise, z. B. übersprungene Datenkategorien.
	var notes: PackedStringArray = []


const MANIFEST_FILE: String = "addon.json"
const DATA_DIR: String = "data"


## Lädt alle Packs unter `root` (z. B. "res://packs/") in `registry`.
static func load_packs(root: String, registry: Registry) -> Report:
	var report := Report.new()
	var manifests: Dictionary = {}  # Pack-ID -> Manifest

	for folder: String in DirAccess.get_directories_at(root):
		var manifest_path: String = root.path_join(folder).path_join(MANIFEST_FILE)
		if not FileAccess.file_exists(manifest_path):
			continue
		var parsed: Variant = _read_json(manifest_path, report, folder)
		if parsed == null:
			continue
		var problem: String = _check_manifest(parsed, folder)
		if not problem.is_empty():
			report.errors.append("Pack „%s“ abgelehnt: %s" % [folder, problem])
			continue
		manifests[folder] = parsed

	for pack_id: String in _load_order(manifests, report):
		# Eine Abhängigkeit kann erst beim Prüfen ihrer Daten abgelehnt worden sein.
		var rejected: PackedStringArray = []
		for dependency: String in manifests[pack_id].get("depends", []):
			if not report.loaded.has(dependency):
				rejected.append(dependency)
		if not rejected.is_empty():
			report.errors.append("Pack „%s“ abgelehnt: Abhängigkeit fehlt oder wurde abgelehnt: %s"
				% [pack_id, ", ".join(rejected)])
			continue
		var data: Variant = _read_pack_data(root.path_join(pack_id), pack_id, report)
		if data == null:
			continue
		var entries: Dictionary = data
		var clash: String = _find_clash(entries, registry)
		if not clash.is_empty():
			report.errors.append("Pack „%s“ abgelehnt: ID %s ist schon vergeben" % [pack_id, clash])
			continue
		for category: StringName in entries:
			for definition: Dictionary in entries[category]:
				registry.register(category, definition)
		report.loaded.append(pack_id)
	return report


## Prüft das Manifest. Leerer Text = in Ordnung.
static func _check_manifest(data: Variant, folder: String) -> String:
	if not data is Dictionary:
		return "addon.json ist kein Objekt"
	var manifest: Dictionary = data
	if manifest.get("id") != folder:
		return "„id“ muss dem Ordnernamen entsprechen (%s)" % folder
	if not _is_number(manifest.get("api_version")):
		return "„api_version“ fehlt"
	var wanted: int = int(manifest["api_version"])
	if wanted != InkoraApi.VERSION:
		return "braucht API-Version %d, das Spiel bietet Version %d" % [wanted, InkoraApi.VERSION]
	if not manifest.get("version") is String:
		return "„version“ fehlt"
	var depends: Variant = manifest.get("depends", [])
	if not depends is Array:
		return "„depends“ muss eine Liste sein"
	for dependency: Variant in depends:
		if not dependency is String:
			return "„depends“ darf nur Pack-IDs enthalten"
	return ""


## Reihenfolge, in der Abhängigkeiten zuerst kommen. Packs mit fehlenden
## oder abgelehnten Abhängigkeiten (auch Kreise) werden abgelehnt.
static func _load_order(manifests: Dictionary, report: Report) -> PackedStringArray:
	var order: PackedStringArray = []
	var pending: PackedStringArray = PackedStringArray(manifests.keys())
	pending.sort()
	var progressed: bool = true
	while progressed and not pending.is_empty():
		progressed = false
		for pack_id: String in pending.duplicate():
			var deps_met: bool = true
			for dependency: String in manifests[pack_id].get("depends", []):
				if not order.has(dependency):
					deps_met = false
			if deps_met:
				order.append(pack_id)
				pending.remove_at(pending.find(pack_id))
				progressed = true
	for pack_id: String in pending:
		var missing: PackedStringArray = []
		for dependency: String in manifests[pack_id].get("depends", []):
			if not order.has(dependency):
				missing.append(dependency)
		report.errors.append("Pack „%s“ abgelehnt: Abhängigkeit fehlt oder wurde abgelehnt: %s"
			% [pack_id, ", ".join(missing)])
	return order


## Liest alle Datendateien eines Packs. Gibt {Kategorie: [Definitionen]} zurück,
## oder null mit Fehler im Bericht, wenn etwas ungültig ist.
static func _read_pack_data(pack_path: String, pack_id: String, report: Report) -> Variant:
	var entries: Dictionary = {}
	var data_path: String = pack_path.path_join(DATA_DIR)
	if not DirAccess.dir_exists_absolute(data_path):
		return entries
	var files: PackedStringArray = DirAccess.get_files_at(data_path)
	files.sort()
	for file: String in files:
		if not file.ends_with(".json"):
			continue
		var category := StringName(file.get_basename())
		if category != InkoraApi.CATEGORY_NEEDS:
			report.notes.append("Pack „%s“: Kategorie „%s“ wird noch nicht unterstützt, übersprungen"
				% [pack_id, category])
			continue
		var parsed: Variant = _read_json(data_path.path_join(file), report, pack_id)
		if parsed == null:
			return null
		if not parsed is Array:
			report.errors.append("Pack „%s“ abgelehnt: %s muss eine Liste sein" % [pack_id, file])
			return null
		var definitions: Array[Dictionary] = []
		for raw: Variant in parsed:
			var result: Variant = _check_need(raw, pack_id)
			if result is String:
				report.errors.append("Pack „%s“ abgelehnt: %s: %s" % [pack_id, file, result])
				return null
			definitions.append(result)
		entries[category] = definitions
	return entries


## Prüft eine Bedürfnis-Definition. Gibt die bereinigte Definition zurück
## oder einen Text mit dem Fehler.
static func _check_need(raw: Variant, pack_id: String) -> Variant:
	if not raw is Dictionary:
		return "Eintrag ist kein Objekt"
	var data: Dictionary = raw
	var id_problem: String = _check_id(data.get("id"), pack_id)
	if not id_problem.is_empty():
		return id_problem
	var id: String = data["id"]
	if not data.get("name") is String or (data["name"] as String).strip_edges().is_empty():
		return "%s: „name“ fehlt" % id
	for field: String in ["max", "start", "decay_per_hour", "critical_below"]:
		if not _is_number(data.get(field)) or float(data[field]) < 0.0:
			return "%s: „%s“ muss eine Zahl ≥ 0 sein" % [id, field]
	var maximum: float = float(data["max"])
	if maximum <= 0.0:
		return "%s: „max“ muss größer als 0 sein" % id
	if float(data["start"]) > maximum:
		return "%s: „start“ ist größer als „max“" % id
	if float(data["critical_below"]) > maximum:
		return "%s: „critical_below“ ist größer als „max“" % id
	return {
		"id": id,
		"name": (data["name"] as String).strip_edges(),
		"max": maximum,
		"start": float(data["start"]),
		"decay_per_hour": float(data["decay_per_hour"]),
		"critical_below": float(data["critical_below"]),
	}


## IDs: `pack:name`, Namensraum = eigenes Pack, Name aus a–z, 0–9, _.
static func _check_id(value: Variant, pack_id: String) -> String:
	if not value is String:
		return "„id“ fehlt"
	var id: String = value
	var parts: PackedStringArray = id.split(":")
	if parts.size() != 2 or parts[0] != pack_id:
		return "ID „%s“ muss mit „%s:“ beginnen" % [id, pack_id]
	var name_pattern := RegEx.create_from_string("^[a-z0-9_]+$")
	if name_pattern.search(parts[1]) == null:
		return "ID „%s“: nach dem Doppelpunkt nur a–z, 0–9 und _" % id
	return ""


static func _find_clash(entries: Dictionary, registry: Registry) -> String:
	for category: StringName in entries:
		for definition: Dictionary in entries[category]:
			if registry.has_entry(category, definition["id"]):
				return definition["id"]
	return ""


static func _read_json(path: String, report: Report, pack_id: String) -> Variant:
	var json := JSON.new()
	var error: Error = json.parse(FileAccess.get_file_as_string(path))
	if error != OK:
		report.errors.append("Pack „%s“ abgelehnt: %s, Zeile %d: %s"
			% [pack_id, path.get_file(), json.get_error_line(), json.get_error_message()])
		return null
	return json.data


static func _is_number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))
