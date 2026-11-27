extends SceneTree
## Führt alle Tests in tests/ aus (Dateien test_*.gd, Methoden test_*).
## Aufruf: godot --headless --path . --script res://tests/run_tests.gd
## Exit-Code 0 = alles grün, 1 = mindestens ein Fehler.
##
## Skriptfehler während eines Tests (z. B. ungültiger Zugriff) brechen den
## Test in GDScript nicht hart ab. Deshalb zählt ein Logger alle Fehler mit,
## und jeder Test mit einem Fehler im Log gilt als fehlgeschlagen.

const TEST_DIR: String = "res://tests/"


class ErrorCounter:
	extends Logger
	var count: int = 0

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, _error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		# Warnungen sind erlaubt; Fehler, Skript- und Shader-Fehler nicht.
		if _error_type != ERROR_TYPE_WARNING:
			count += 1


func _initialize() -> void:
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var passed: int = 0
	var failed: int = 0
	var files: PackedStringArray = DirAccess.get_files_at(TEST_DIR)
	files.sort()
	for file: String in files:
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script: GDScript = load(TEST_DIR + file)
		for method: Dictionary in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			var case: TestCase = script.new()
			var errors_before: int = errors.count
			case.call(name)
			if errors.count > errors_before:
				case.failures.append("%d Skriptfehler im Log (siehe oben)" % (errors.count - errors_before))
			if case.failures.is_empty():
				passed += 1
				print("  ok    %s :: %s" % [file, name])
			else:
				failed += 1
				print("  FEHLER %s :: %s" % [file, name])
				for failure: String in case.failures:
					print("         - " + failure)
	print("%d bestanden, %d fehlgeschlagen" % [passed, failed])
	OS.remove_logger(errors)
	quit(1 if failed > 0 else 0)
