extends TestCase
## Architektur-Wachen, die bei jedem Testlauf prüfen, was CLAUDE.md verlangt.


## M1-Kriterium und Regel 3: Der Kern enthält keine einzige Inhaltsdefinition.
## Geprüft wird, dass kein Skript in core/ oder server/ eine Pack-ID nennt.
func test_core_and_server_contain_no_content_ids() -> void:
	var id_pattern := RegEx.create_from_string("[\"']inkora:[a-z0-9_]+[\"']")
	for path: String in _scripts_in("res://core/") + _scripts_in("res://server/"):
		var source: String = FileAccess.get_file_as_string(path)
		var found: RegExMatch = id_pattern.search(source)
		check(found == null, "%s nennt Inhalt %s" % [path, found.get_string() if found else ""])


## ADR-005: Der Client liest keine Pack-Dateien, er bekommt alles vom Server.
func test_client_does_not_read_packs() -> void:
	for path: String in _scripts_in("res://client/"):
		var source: String = FileAccess.get_file_as_string(path)
		for word: String in ["PackLoader", "res://packs", "Registry.new"]:
			check(not source.contains(word), "%s verwendet %s" % [path, word])


func _scripts_in(dir_path: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for file: String in DirAccess.get_files_at(dir_path):
		if file.ends_with(".gd"):
			result.append(dir_path + file)
	for sub: String in DirAccess.get_directories_at(dir_path):
		result.append_array(_scripts_in(dir_path + sub + "/"))
	return result
