# ADR-007: Tagebuch mit verblassender Tinte

Status: akzeptiert
Datum: 2026-11-27

## Kontext
M1 verlangt: Ein Tagebucheintrag entsteht und verblasst mit der Zeit. Die Vision sagt: „Einträge verblassen wie Tinte; ein Wiederbesuch frischt sie auf.“ Regel 6: Das Tagebuch gehört dem Spieler, nie der Welt. Regel 3: Spieltexte sind Inhalt und gehören ins Pack.

**Qualitäten (priorisiert)**
1. Zustand pro Spieler, gerechnet im Server
2. Kein Spieltext im Kern
3. Die Oberfläche zeigt den wahren Tintenstand

## Optionen
**A) Text am Gegenstand (`journal_on_eat`), Eintrag beim Essen (gewählt)**
- \+ klein, prüfbar, ohne Skripte
- − nur für Essen; andere Anlässe brauchen später einen allgemeineren Weg

**B) Pack-Skripte reagieren auf `core:item_eaten` und rufen eine API-Aktion auf**
- \+ der allgemeine Weg aus ADR-001 (Ereignisse und Aktionen)
- − Skripte aus Packs laden heißt Sicherheit und Sandbox klären; zu groß für M1

## Entscheidung
Wir wählen **A** für M1. Gegenstände dürfen `journal_on_eat` tragen (Text, höchstens 500 Zeichen). Isst ein Spieler so einen Gegenstand, schreibt der Server einen Eintrag in **dessen** Tagebuch und veröffentlicht `core:journal_entry_written` („Tagebucheintrag geschrieben“ aus ADR-001).

Ein Eintrag hat `id`, `text`, `written_at` (Spielstunde) und `ink` von 1 (frisch) bis 0 (verblasst). Die Tinte nimmt gleichmäßig ab: in 48 Spielstunden von 1 auf 0. Das ist eine Regel des Kerns, kein Inhalt. Bei 0 bleibt der Eintrag stehen, ist aber nicht mehr lesbar: Die Oberfläche zeigt „verblasst“ statt des Textes.

## Konsequenzen
- Der Client bekommt das Tagebuch im Snapshot und zeigt es mit der Aktion `journal`. Die Deckkraft folgt dem Tintenstand.
- Spielzeit: Der Server zählt Spielstunden; Tag 1 beginnt um 08:00 (`WorldClock`).
- Offen und als Nächstes zu entscheiden:
  - Der Spieler wählt selbst, was er aufschreibt (Kernregel „Was du nicht aufschreibst …“).
  - Wiederbesuch frischt auf (z. B. am Ort des Eintrags).
  - Was sich in der Welt ändern darf, wenn nichts mehr lesbar notiert ist.
- Neu prüfen: wenn Pack-Skripte (Option B) kommen; dann wird `journal_on_eat` zu einem Spezialfall davon.
