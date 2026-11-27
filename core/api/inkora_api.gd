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
