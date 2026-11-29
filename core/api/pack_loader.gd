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
## Höchstlänge eines Ortsnamens in Platzierungen.
const MAX_PLACE_LENGTH: int = 60
## Größter erlaubter Drift-Radius in Metern.
const MAX_DRIFT_RADIUS: float = 30.0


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
		var data: Variant = _read_pack_data(root.path_join(pack_id), pack_id, report, registry)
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
static func _read_pack_data(pack_path: String, pack_id: String, report: Report, registry: Registry) -> Variant:
	var raw_by_category: Dictionary = {}
	var data_path: String = pack_path.path_join(DATA_DIR)
	if DirAccess.dir_exists_absolute(data_path):
		var files: PackedStringArray = DirAccess.get_files_at(data_path)
		files.sort()
		for file: String in files:
			if not file.ends_with(".json"):
				continue
			var category := StringName(file.get_basename())
			if not InkoraApi.CATEGORY_ORDER.has(category):
				report.notes.append("Pack „%s“: Kategorie „%s“ wird noch nicht unterstützt, übersprungen"
					% [pack_id, category])
				continue
			var parsed: Variant = _read_json(data_path.path_join(file), report, pack_id)
			if parsed == null:
				return null
			if not parsed is Array:
				report.errors.append("Pack „%s“ abgelehnt: %s muss eine Liste sein" % [pack_id, file])
				return null
			raw_by_category[category] = parsed

	var entries: Dictionary = {}  # Kategorie -> Array[Dictionary]
	var known := func(category: StringName, id: String) -> bool:
		if registry.has_entry(category, id):
			return true
		for definition: Dictionary in entries.get(category, []):
			if definition["id"] == id:
				return true
		return false
	var context := {"pack_id": pack_id, "pack_path": pack_path, "known": known, "report": report}

	for category: StringName in InkoraApi.CATEGORY_ORDER:
		if not raw_by_category.has(category):
			continue
		var definitions: Array[Dictionary] = []
		entries[category] = definitions
		for raw: Variant in raw_by_category[category]:
			var result: Variant = _check_entry(category, raw, context)
			if result is String:
				report.errors.append("Pack „%s“ abgelehnt: %s.json: %s" % [pack_id, category, result])
				return null
			for definition: Dictionary in definitions:
				if definition["id"] == result["id"]:
					report.errors.append("Pack „%s“ abgelehnt: %s.json: ID %s doppelt"
						% [pack_id, category, result["id"]])
					return null
			definitions.append(result)
	return entries


## Prüft einen Eintrag einer Kategorie. Gibt die bereinigte Definition zurück
## oder einen Text mit dem Fehler.
static func _check_entry(category: StringName, raw: Variant, context: Dictionary) -> Variant:
	if not raw is Dictionary:
		return "Eintrag ist kein Objekt"
	var data: Dictionary = raw
	var id_problem: String = _check_id(data.get("id"), context["pack_id"])
	if not id_problem.is_empty():
		return id_problem
	var result: Variant
	match category:
		InkoraApi.CATEGORY_NEEDS:
			result = _check_need(data)
		InkoraApi.CATEGORY_ITEMS:
			result = _check_item(data, context)
		InkoraApi.CATEGORY_WORLD_ITEMS:
			result = _check_world_item(data, context)
		InkoraApi.CATEGORY_PLANTS:
			result = _check_plant(data, context)
		InkoraApi.CATEGORY_SCATTER:
			result = _check_scatter(data, context)
		InkoraApi.CATEGORY_ANIMALS:
			result = _check_animal(data, context)
		InkoraApi.CATEGORY_WATER:
			result = _check_water(data, context)
		InkoraApi.CATEGORY_SOUNDS:
			result = _check_sound(data, context)
	if result is Dictionary:
		_note_unknown_fields(data, result, category, context)
	return result


## Bedürfnis (ADR-005).
static func _check_need(data: Dictionary) -> Variant:
	var id: String = data["id"]
	var name_problem: String = _check_name(data, id)
	if not name_problem.is_empty():
		return name_problem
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
	var result: Dictionary = {
		"id": id,
		"name": (data["name"] as String).strip_edges(),
		"max": maximum,
		"start": float(data["start"]),
		"decay_per_hour": float(data["decay_per_hour"]),
		"critical_below": float(data["critical_below"]),
	}
	# Darstellung (M5), beide optional: Balkenfarbe und Satz, wenn es knapp wird.
	if data.has("color"):
		if not data["color"] is String or not Color.html_is_valid(data["color"]):
			return "%s: „color“ muss eine Farbe wie \"#c98b3e\" sein" % id
		result["color"] = data["color"]
	if data.has("warning"):
		var warning_problem: String = _check_text(data["warning"], "warning", id, 200)
		if not warning_problem.is_empty():
			return warning_problem
		result["warning"] = (data["warning"] as String).strip_edges()
	return result


## Gegenstand (ADR-006).
static func _check_item(data: Dictionary, context: Dictionary) -> Variant:
	var id: String = data["id"]
	var name_problem: String = _check_name(data, id)
	if not name_problem.is_empty():
		return name_problem

	var satisfies: Dictionary = {}
	var raw_satisfies: Variant = data.get("satisfies", {})
	if not raw_satisfies is Dictionary:
		return "%s: „satisfies“ muss ein Objekt sein (Bedürfnis-ID → Menge)" % id
	var known: Callable = context["known"]
	for need_id: Variant in raw_satisfies:
		if not need_id is String or not known.call(InkoraApi.CATEGORY_NEEDS, need_id):
			return "%s: Bedürfnis „%s“ ist unbekannt" % [id, need_id]
		var amount: Variant = raw_satisfies[need_id]
		if not _is_number(amount) or float(amount) <= 0.0:
			return "%s: Menge für „%s“ muss eine Zahl > 0 sein" % [id, need_id]
		satisfies[need_id] = float(amount)

	var visual_result: Dictionary = _check_visual(data, id, context)
	if visual_result.has("error"):
		return visual_result["error"]
	var visual_path: String = visual_result["path"]

	var result: Dictionary = {
		"id": id,
		"name": (data["name"] as String).strip_edges(),
		"satisfies": satisfies,
		"visual": visual_path,
	}
	# Tagebuchtexte für notierbare Momente (ADR-008), beide optional.
	for field: String in ["journal_on_find", "journal_on_eat"]:
		if not data.has(field):
			continue
		var text_problem: String = _check_text(data[field], field, id, JournalSystem.MAX_TEXT_LENGTH)
		if not text_problem.is_empty():
			return text_problem
		result[field] = (data[field] as String).strip_edges()
	if result.has("journal_on_eat") and satisfies.is_empty():
		return "%s: „journal_on_eat“ ohne „satisfies“ – der Gegenstand ist nicht essbar" % id
	return result


## Platzierung eines Gegenstands im Tal (ADR-006).
static func _check_world_item(data: Dictionary, context: Dictionary) -> Variant:
	var id: String = data["id"]
	var item: Variant = data.get("item")
	var known: Callable = context["known"]
	if not item is String or not known.call(InkoraApi.CATEGORY_ITEMS, item):
		return "%s: Gegenstand „%s“ ist unbekannt" % [id, item]
	var limit: float = ValleyTerrain.SIZE * 0.5
	for field: String in ["x", "z"]:
		if not _is_number(data.get(field)) or absf(float(data[field])) > limit:
			return "%s: „%s“ muss eine Zahl zwischen -%d und %d sein" % [id, field, limit, limit]
	var result: Dictionary = {
		"id": id,
		"item": item,
		"x": float(data["x"]),
		"z": float(data["z"]),
	}
	# Wie weit die Platzierung wandern darf, wenn niemand sie notiert hat (ADR-008).
	if data.has("drift_radius"):
		var radius: Variant = data["drift_radius"]
		if not _is_number(radius) or float(radius) < 0.0 or float(radius) > MAX_DRIFT_RADIUS:
			return "%s: „drift_radius“ muss eine Zahl zwischen 0 und %d sein" % [id, MAX_DRIFT_RADIUS]
		result["drift_radius"] = float(radius)
	# Ortsname für das Tagebuch (ADR-008), optional.
	if data.has("place"):
		var place_problem: String = _check_text(data["place"], "place", id, MAX_PLACE_LENGTH)
		if not place_problem.is_empty():
			return place_problem
		result["place"] = (data["place"] as String).strip_edges()
	return result


## Grafikpfad im eigenen Pack (ADR-006). Gibt {"path": …} oder {"error": …} zurück.
static func _check_visual(data: Dictionary, id: String, context: Dictionary) -> Dictionary:
	var visual: Variant = data.get("visual")
	if not visual is String or (visual as String).is_empty():
		return {"error": "%s: „visual“ fehlt" % id}
	var relative: String = visual
	if relative.contains("..") or relative.contains("://") or relative.begins_with("/"):
		return {"error": "%s: „visual“ muss ein Pfad im eigenen Pack sein" % id}
	if not ["tscn", "glb", "gltf"].has(relative.get_extension().to_lower()):
		return {"error": "%s: „visual“ muss eine .tscn-, .glb- oder .gltf-Datei sein" % id}
	var visual_path: String = (context["pack_path"] as String).path_join(relative)
	if not ResourceLoader.exists(visual_path):
		return {"error": "%s: Grafik %s nicht gefunden" % [id, relative]}
	return {"path": visual_path}


## Pflanze (ADR-009).
static func _check_plant(data: Dictionary, context: Dictionary) -> Variant:
	var id: String = data["id"]
	var name_problem: String = _check_name(data, id)
	if not name_problem.is_empty():
		return name_problem
	var visual_result: Dictionary = _check_visual(data, id, context)
	if visual_result.has("error"):
		return visual_result["error"]
	var radius: Variant = data.get("collision_radius", 0.0)
	if not _is_number(radius) or float(radius) < 0.0 or float(radius) > 3.0:
		return "%s: „collision_radius“ muss eine Zahl zwischen 0 und 3 sein" % id
	return {
		"id": id,
		"name": (data["name"] as String).strip_edges(),
		"visual": visual_result["path"],
		"collision_radius": float(radius),
	}


## Streuregel (ADR-009). Fehlende Felder bekommen ihre Standardwerte.
static func _check_scatter(data: Dictionary, context: Dictionary) -> Variant:
	var id: String = data["id"]
	var plant: Variant = data.get("plant")
	var known: Callable = context["known"]
	if not plant is String or not known.call(InkoraApi.CATEGORY_PLANTS, plant):
		return "%s: Pflanze „%s“ ist unbekannt" % [id, plant]
	var count: Variant = data.get("count")
	if not _is_number(count) or float(count) != floorf(float(count)) or int(count) < 1 or int(count) > 2000:
		return "%s: „count“ muss eine ganze Zahl zwischen 1 und 2000 sein" % id
	var result: Dictionary = {"id": id, "plant": plant, "count": int(count)}
	# Feld: [Standard, kleinster, größter Wert]
	var ranges: Dictionary = {
		"slope_min": [0.0, 0.0, 3.0],
		"slope_max": [0.6, 0.0, 3.0],
		"spacing": [3.0, 0.5, 20.0],
		"scale_min": [0.85, 0.5, 2.0],
		"scale_max": [1.15, 0.5, 2.0],
		"height_min": [-1000.0, -1000.0, 1000.0],
		"height_max": [1000.0, -1000.0, 1000.0],
	}
	for field: String in ranges:
		var limits: Array = ranges[field]
		var value: Variant = data.get(field, limits[0])
		if not _is_number(value) or float(value) < limits[1] or float(value) > limits[2]:
			return "%s: „%s“ muss eine Zahl zwischen %s und %s sein" % [id, field, limits[1], limits[2]]
		result[field] = float(value)
	if result["slope_min"] > result["slope_max"]:
		return "%s: „slope_min“ ist größer als „slope_max“" % id
	if result["scale_min"] > result["scale_max"]:
		return "%s: „scale_min“ ist größer als „scale_max“" % id
	if result["height_min"] > result["height_max"]:
		return "%s: „height_min“ ist größer als „height_max“" % id
	return result


## Was Trinken am Wasser bewirkt (ADR-013).
static func _check_water(data: Dictionary, context: Dictionary) -> Variant:
	var id: String = data["id"]
	var name_problem: String = _check_name(data, id)
	if not name_problem.is_empty():
		return name_problem
	var raw_satisfies: Variant = data.get("satisfies", {})
	if not raw_satisfies is Dictionary or (raw_satisfies as Dictionary).is_empty():
		return "%s: „satisfies“ muss ein Objekt mit mindestens einem Bedürfnis sein" % id
	var known: Callable = context["known"]
	var satisfies: Dictionary = {}
	for need_id: Variant in raw_satisfies:
		if not need_id is String or not known.call(InkoraApi.CATEGORY_NEEDS, need_id):
			return "%s: Bedürfnis „%s“ ist unbekannt" % [id, need_id]
		var amount: Variant = raw_satisfies[need_id]
		if not _is_number(amount) or float(amount) <= 0.0:
			return "%s: Menge für „%s“ muss eine Zahl > 0 sein" % [id, need_id]
		satisfies[need_id] = float(amount)
	var result: Dictionary = {"id": id, "name": (data["name"] as String).strip_edges(), "satisfies": satisfies}
	if data.has("place"):
		var place_problem: String = _check_text(data["place"], "place", id, MAX_PLACE_LENGTH)
		if not place_problem.is_empty():
			return place_problem
		result["place"] = (data["place"] as String).strip_edges()
	if data.has("journal_on_use"):
		var text_problem: String = _check_text(data["journal_on_use"], "journal_on_use", id, JournalSystem.MAX_TEXT_LENGTH)
		if not text_problem.is_empty():
			return text_problem
		result["journal_on_use"] = (data["journal_on_use"] as String).strip_edges()
	return result


## Tier (ADR-012). Fehlende Felder bekommen ihre Standardwerte.
static func _check_animal(data: Dictionary, context: Dictionary) -> Variant:
	var id: String = data["id"]
	var name_problem: String = _check_name(data, id)
	if not name_problem.is_empty():
		return name_problem
	var visual_result: Dictionary = _check_visual(data, id, context)
	if visual_result.has("error"):
		return visual_result["error"]
	var movement: Variant = data.get("movement")
	if not movement in ["ground", "air"]:
		return "%s: „movement“ muss \"ground\" oder \"air\" sein" % id
	var count: Variant = data.get("count")
	if not _is_number(count) or float(count) != floorf(float(count)) or int(count) < 1 or int(count) > 60:
		return "%s: „count“ muss eine ganze Zahl zwischen 1 und 60 sein" % id
	var speed: Variant = data.get("speed", 1.0)
	if not _is_number(speed) or float(speed) <= 0.0 or float(speed) > 20.0:
		return "%s: „speed“ muss eine Zahl über 0 und höchstens 20 sein" % id
	var flee_speed: Variant = data.get("flee_speed", float(speed) * 2.0)
	if not _is_number(flee_speed) or float(flee_speed) <= 0.0 or float(flee_speed) > 30.0:
		return "%s: „flee_speed“ muss eine Zahl über 0 und höchstens 30 sein" % id
	var flee_distance: Variant = data.get("flee_distance", 8.0)
	if not _is_number(flee_distance) or float(flee_distance) < 0.0 or float(flee_distance) > 40.0:
		return "%s: „flee_distance“ muss eine Zahl zwischen 0 und 40 sein" % id
	var active: Variant = data.get("active", "always")
	if not active in ["day", "night", "always"]:
		return "%s: „active“ muss \"day\", \"night\" oder \"always\" sein" % id
	var height: Variant = data.get("flight_height", [0.5, 2.0])
	if not height is Array or (height as Array).size() != 2 or not _is_number(height[0]) or not _is_number(height[1]) \
			or float(height[0]) < 0.0 or float(height[1]) > 60.0 or float(height[0]) > float(height[1]):
		return "%s: „flight_height“ muss [min, max] mit 0 ≤ min ≤ max ≤ 60 sein" % id
	# Rufe (ADR-014): eine Klangdatei oder eine Liste von Varianten.
	var calls: PackedStringArray = []
	if data.has("call"):
		var raw_calls: Variant = data["call"]
		var list: Array = raw_calls if raw_calls is Array else [raw_calls]
		if list.is_empty() or list.size() > 8:
			return "%s: „call“ muss eine Klangdatei oder eine Liste mit 1 bis 8 Dateien sein" % id
		for entry: Variant in list:
			var call_result: Dictionary = _check_sound_file(entry, "call", id, context)
			if call_result.has("error"):
				return call_result["error"]
			calls.append(call_result["path"])
	var call_every: Variant = data.get("call_every", 10.0)
	if not _is_number(call_every) or float(call_every) < 1.0 or float(call_every) > 600.0:
		return "%s: „call_every“ muss eine Zahl zwischen 1 und 600 (Sekunden) sein" % id
	return {
		"call": calls,  # immer als Liste von Pfaden
		"call_every": float(call_every),
		"id": id,
		"name": (data["name"] as String).strip_edges(),
		"visual": visual_result["path"],
		"movement": movement,
		"count": int(count),
		"speed": float(speed),
		"flee_speed": float(flee_speed),
		"flee_distance": float(flee_distance),
		"active": active,
		"flight_height": [float(height[0]), float(height[1])],
	}


## Klang einer Rolle (ADR-014).
static func _check_sound(data: Dictionary, context: Dictionary) -> Variant:
	var id: String = data["id"]
	var role: Variant = data.get("role")
	if not role in InkoraApi.SOUND_ROLES:
		return "%s: „role“ muss eine von %s sein" % [id, ", ".join(InkoraApi.SOUND_ROLES)]
	var file_result: Dictionary = _check_sound_file(data.get("file"), "file", id, context)
	if file_result.has("error"):
		return file_result["error"]
	var time: Variant = data.get("time", "always")
	if not time in ["day", "night", "always"]:
		return "%s: „time“ muss \"day\", \"night\" oder \"always\" sein" % id
	if data.has("time") and role != "ambient":
		return "%s: „time“ gibt es nur bei der Rolle ambient" % id
	var volume: Variant = data.get("volume_db", 0.0)
	if not _is_number(volume) or float(volume) < -40.0 or float(volume) > 6.0:
		return "%s: „volume_db“ muss eine Zahl zwischen -40 und 6 sein" % id
	return {"id": id, "role": role, "file": file_result["path"], "time": time, "volume_db": float(volume)}


## Klangdatei im eigenen Pack (.wav oder .ogg). Gibt {"path"} oder {"error"} zurück.
static func _check_sound_file(value: Variant, field: String, id: String, context: Dictionary) -> Dictionary:
	if not value is String or (value as String).is_empty():
		return {"error": "%s: „%s“ fehlt" % [id, field]}
	var relative: String = value
	if relative.contains("..") or relative.contains("://") or relative.begins_with("/"):
		return {"error": "%s: „%s“ muss ein Pfad im eigenen Pack sein" % [id, field]}
	if not ["wav", "ogg"].has(relative.get_extension().to_lower()):
		return {"error": "%s: „%s“ muss eine .wav- oder .ogg-Datei sein" % [id, field]}
	var sound_path: String = (context["pack_path"] as String).path_join(relative)
	if not ResourceLoader.exists(sound_path):
		return {"error": "%s: Klang %s nicht gefunden" % [id, relative]}
	return {"path": sound_path}


static func _check_name(data: Dictionary, id: String) -> String:
	if not data.get("name") is String or (data["name"] as String).strip_edges().is_empty():
		return "%s: „name“ fehlt" % id
	return ""


## Nicht leerer Text mit Höchstlänge. Leerer Rückgabetext = in Ordnung.
static func _check_text(value: Variant, field: String, id: String, max_length: int) -> String:
	if not value is String or (value as String).strip_edges().is_empty():
		return "%s: „%s“ muss ein Text sein" % [id, field]
	if (value as String).strip_edges().length() > max_length:
		return "%s: „%s“ ist länger als %d Zeichen" % [id, field, max_length]
	return ""


## Felder, die der Kern nicht kennt, stehen als Hinweis im Bericht.
static func _note_unknown_fields(data: Dictionary, result: Dictionary, category: StringName, context: Dictionary) -> void:
	var report: Report = context["report"]
	for field: Variant in data:
		if not result.has(field):
			report.notes.append("Pack „%s“: %s.json: Feld „%s“ bei %s wird noch nicht unterstützt, ignoriert"
				% [context["pack_id"], category, field, data["id"]])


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
