class_name Registry
extends RefCounted
## Sammlung aller Definitionen aus den Packs, nach Kategorie und ID.
##
## Füllt sich beim Laden der Packs und ändert sich danach nicht mehr.
## Definitionen sind schreibgeschützt, damit niemand sie unterwegs verbiegt.

var _entries: Dictionary = {}  # StringName (Kategorie) -> Dictionary (ID -> Definition)


## Trägt eine Definition ein. Gibt false zurück, wenn die ID schon vergeben ist.
func register(category: StringName, definition: Dictionary) -> bool:
	var id: String = definition.get("id", "")
	var bucket: Dictionary = _entries.get(category, {})
	if id.is_empty() or bucket.has(id):
		return false
	var frozen: Dictionary = definition.duplicate(true)
	frozen.make_read_only()
	bucket[id] = frozen
	_entries[category] = bucket
	return true


func has_entry(category: StringName, id: String) -> bool:
	return (_entries.get(category, {}) as Dictionary).has(id)


## Die Definition oder ein leeres Dictionary, wenn es sie nicht gibt.
func get_entry(category: StringName, id: String) -> Dictionary:
	return (_entries.get(category, {}) as Dictionary).get(id, {})


## Alle IDs einer Kategorie, alphabetisch sortiert.
func ids(category: StringName) -> PackedStringArray:
	var result := PackedStringArray((_entries.get(category, {}) as Dictionary).keys())
	result.sort()
	return result
