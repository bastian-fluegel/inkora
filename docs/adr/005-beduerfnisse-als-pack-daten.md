# ADR-005: Bedürfnisse als Pack-Daten, Pack-Loader mit API-Version

Status: akzeptiert
Datum: 2026-11-27

## Kontext
M1 verlangt einen Wert, der mit der Zeit sinkt (Hunger). Regel 3 sagt: Der Kern enthält keine Inhalte. Die Vision nennt mehrere Bedürfnisse (Essen, Trinken, Energie, Wärme), und Addons sollen eigene hinzufügen können. Zu entscheiden war: Ist Hunger Kern oder Inhalt, und wie kommt er ins Spiel?

**Qualitäten (priorisiert)**
1. Der Kern bleibt frei von Inhalten (Regel 3, M1-Kriterium)
2. Addons können alles, was das Basisspiel kann (ADR-001)
3. Die Oberfläche zeigt den wahren Wert (nicht verhandelbar)

## Optionen
**A) Bedürfnisse als Daten aus Packs, Mechanik im Kern (gewählt)**
- \+ Hunger, Durst, Wärme sind Einträge in `data/needs.json`, kein Code
- \+ fremde Addons können Bedürfnisse hinzufügen, ohne den Kern zu ändern
- \+ der Pack-Loader wird ab jetzt benutzt und getestet
- − der Loader kommt einen Schritt früher als geplant

**B) Hunger fest im Kern**
- \+ am schnellsten
- − verletzt Regel 3; jedes weitere Bedürfnis braucht eine Kernänderung

## Entscheidung
Wir wählen **A**. Die API-Datenschicht aus ADR-001 bekommt die Kategorie **Bedürfnisse** (`data/needs.json`). Der Kern liefert die Mechanik:

| Feld | Bedeutung |
|---|---|
| `id` | `pack:name`, Namensraum muss zum Pack passen |
| `name` | Anzeigename (Deutsch) |
| `max` | Höchstwert, z. B. 100 |
| `start` | Wert beim Spielstart |
| `decay_per_hour` | Abnahme pro Spielstunde |
| `critical_below` | darunter gilt das Bedürfnis als kritisch |

Der Pack-Loader (`core/api/pack_loader.gd`) liest jedes `packs/*/addon.json`. Er lehnt ein Pack ab, statt abzustürzen, wenn
- die API-Version nicht passt (klare Meldung mit beiden Versionen),
- eine Abhängigkeit fehlt,
- eine ID den falschen Namensraum hat oder ein Feld ungültig ist.

Datenkategorien, die der Kern noch nicht kennt, überspringt er mit einem Hinweis.

## Konsequenzen
- Das Basisspiel definiert `inkora:satiety` („Sättigung“). Der Wert sinkt; 100 heißt satt. So zeigt die Anzeige ohne Umdeutung, was ist.
- Unterschreitet ein Bedürfnis seine Schwelle, veröffentlicht der Server `core:need_critical` (das „Zustand kritisch“ aus ADR-001). Bei 0 bleibt der Wert stehen; was dann passiert, ist noch offen.
- Spielzeit: vorerst 1 Spielstunde = 60 Sekunden (`WorldClock`). Wird mit Tag und Nacht neu entschieden.
- Der Client bekommt die Definitionen (Name, Höchstwert, Schwelle) in der Begrüßung und die Werte im Snapshot. Er liest keine Pack-Dateien.
- Neu prüfen: wenn Bedürfnisse sich gegenseitig beeinflussen sollen (z. B. Kälte lässt Hunger schneller sinken).
