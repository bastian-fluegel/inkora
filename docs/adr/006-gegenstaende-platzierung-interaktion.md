# ADR-006: Gegenstände, Platzierung in der Welt, Interaktion

Status: akzeptiert
Datum: 2026-11-27

## Kontext
M1 verlangt einen Apfel, der aus `packs/inkora` über die API registriert, im Tal gefunden und gegessen wird. Zu entscheiden war: Wie beschreibt ein Pack einen Gegenstand und seine Grafik? Wie kommt er in die Welt? Und wie wählt der Spieler ihn aus, ohne dass der Client etwas entscheidet?

**Qualitäten (priorisiert)**
1. Server = Wahrheit: Nur der Server entscheidet, ob gegessen wird
2. Austauschbare Darstellung (Regel 9): Grafik ist eine Datei, keine Logik
3. Addons können dasselbe wie das Basisspiel

## Entscheidung

**Gegenstände** (`data/items.json`):

| Feld | Bedeutung |
|---|---|
| `id`, `name` | wie bei Bedürfnissen |
| `satisfies` | Bedürfnis-ID → Menge beim Essen; ohne Eintrag nicht essbar. Bedürfnisse aus dem eigenen Pack oder aus Abhängigkeiten |
| `visual` | Pfad zur Grafik **im eigenen Pack** (`.tscn`, `.glb`, `.gltf`), ohne `..` |

**Platzierungen** (`data/world_items.json`): `id` (`pack:name`), `item` (Gegenstands-ID), `x`, `z` (Meter im Tal; die Höhe ergibt sich aus dem Gelände). Platzierungen haben eigene IDs, damit Tagebuch und Weltänderungen sich später auf genau diesen Apfel beziehen können. Das ist keine Weltgenerierung, sondern Inhalt an festen Orten.

Felder, die der Kern noch nicht kennt (z. B. `spoils_after_days`), stehen als Hinweis im Ladebericht und werden ignoriert. Kategorien werden in fester Reihenfolge geprüft: Bedürfnisse, dann Gegenstände, dann Platzierungen.

**Interaktion:** Der Client schlägt vor, der Server prüft.
- Der Client zeigt Gegenstände aus dem Snapshot und bestimmt, welcher im Blick liegt (Fokus, `Interaction.pick_focus` in `core/world`). Bei der Aktion `interact` schickt er dessen Platzierungs-ID als `interact_target`.
- Der Server prüft: Gibt es die Platzierung, ist sie in Reichweite (2,5 m vom Auge plus 0,5 m Toleranz), ist der Gegenstand essbar? Erst dann füllt er die Bedürfnisse auf (höchstens bis `max`), entfernt die Platzierung und veröffentlicht `core:item_eaten`.

## Konsequenzen
- Der Client lädt Grafikdateien, deren Pfad der Server in der Begrüßung schickt. Pack-Daten liest er weiterhin nicht (ADR-005).
- Es gibt noch kein Inventar: `interact` auf Essbares heißt essen. Aufheben und Tragen kommen, wenn es gebraucht wird.
- Gegessene Äpfel sind eine Weltänderung für alle Spieler; Nachwachsen und Verderben sind offen.
- Neu prüfen: wenn Gegenstände andere Wirkungen als Essen bekommen oder Addons Gegenstände per Skript platzieren sollen.
