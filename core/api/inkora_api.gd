class_name InkoraApi
extends RefCounted
## Version der Addon-API (Regel 5, ADR-001).
##
## Inkompatible Änderung = neue Hauptversion. Packs geben in `addon.json`
## unter `api_version` an, für welche Version sie gebaut sind. Passt sie
## nicht, lehnt der Pack-Loader das Pack mit klarer Meldung ab.

const VERSION: int = 1

## Datenkategorien, die der Kern versteht (Dateiname in `data/` ohne `.json`).
const CATEGORY_NEEDS: StringName = &"needs"
const CATEGORY_ITEMS: StringName = &"items"
const CATEGORY_WORLD_ITEMS: StringName = &"world_items"
const CATEGORY_PLANTS: StringName = &"plants"
const CATEGORY_SCATTER: StringName = &"scatter"
const CATEGORY_ANIMALS: StringName = &"animals"
const CATEGORY_WATER: StringName = &"water"
const CATEGORY_SOUNDS: StringName = &"sounds"
## Rollen, für die Packs Klänge liefern können (ADR-014). Wann sie erklingen,
## entscheidet der Client; der Kern enthält keine Klänge.
const SOUND_ROLES: Array[String] = ["ambient", "water", "steps", "steps_water"]

## Reihenfolge, in der Kategorien geprüft werden: Spätere dürfen auf frühere verweisen.
const CATEGORY_ORDER: Array[StringName] = [
	CATEGORY_NEEDS, CATEGORY_ITEMS, CATEGORY_WORLD_ITEMS, CATEGORY_PLANTS, CATEGORY_SCATTER, CATEGORY_ANIMALS, CATEGORY_WATER,
	CATEGORY_SOUNDS,
]
