class_name TestCase
extends RefCounted
## Basis für Tests. Jede Methode, die mit `test_` beginnt, ist ein Test.
## Ausgeführt von tests/run_tests.gd.

var failures: PackedStringArray = []


## Hält einen Fehler fest, wenn `condition` nicht stimmt.
func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
