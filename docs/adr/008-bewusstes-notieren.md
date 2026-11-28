# ADR-008: Bewusstes Notieren – die Kernregel als Mechanik

Status: akzeptiert
Datum: 2026-11-28

## Kontext
Die Kernregel lautet: **Was der Spieler nicht in sein Tagebuch schreibt, kann sich verändern.** In M1 entsteht der Eintrag noch von selbst (ADR-007). Damit die Regel greift, muss Notieren eine Entscheidung des Spielers sein, und die Welt muss erkennen können, was notiert ist.

Bastian hat entschieden: Notieren ist eine **bewusste Handlung**, keine freie Texteingabe.

**Qualitäten (priorisiert)**
1. Die Welt kann prüfen, was notiert ist (Eintrag ist mit Ort und Platzierung verknüpft)
2. Die Oberfläche lügt nie: Verändert wird nur die Welt, nie ein Eintrag
3. Bedienbar mit Tastatur, Gamepad und später Touch (eine Aktion, kein Tippen)

## Optionen
**A) Bewusste Handlung bei bemerkenswerten Momenten (gewählt)**
- \+ Eintrag kennt Ort und Quelle, die Welt kann darauf reagieren
- \+ eine Taste, überall bedienbar
- − Spieler schreibt keine eigenen Worte; Texte kommen aus dem Pack

**B) Freie eigene Sätze**
- \+ sehr persönlich
- − die Welt versteht freien Text nicht; Kernregel kaum umsetzbar; Tippen auf Gamepad mühsam

**C) Beides**
- \+ Mechanik plus persönliche Notiz
- − größer; kann später als Ergänzung zu A kommen

## Entscheidung
**Bemerkenswerte Momente.** Der Server bietet einem Spieler an, einen Moment zu notieren:
- **Fund:** Der Spieler kommt zum ersten Mal auf 4 m an eine Platzierung heran, deren Gegenstand `journal_on_find` hat.
- **Essen:** Der Spieler isst einen Gegenstand mit `journal_on_eat`.

Ein Angebot gilt 8 Sekunden, und es gibt immer nur eines. Ein neuer Fund wartet, bis das laufende Angebot vorbei ist (sonst ginge ein Fund verloren, nur weil zwei gleichzeitig kamen). Essen ist eine bewusste Handlung und ersetzt ein laufendes Angebot. Jeder Moment wird pro Spieler nur einmal angeboten. Wer ihn verstreichen lässt, hat ihn nicht notiert.

**Notieren** ist die Aktion `note` (N, Gamepad Y). Der Client schickt die ID des Angebots, der Server prüft, dass es noch gilt, und schreibt den Eintrag. Ein Eintrag enthält zusätzlich: `kind` (find/eat), `source` (Platzierungs-ID), `position` und `place` (Ortsname aus dem Pack, optional).

**Pack-Format:**
- Gegenstände: `journal_on_find` (neu, jeder Gegenstand), `journal_on_eat` (nur Essbares)
- Platzierungen: `place` (optional, höchstens 60 Zeichen), z. B. „bei der Senke“

## Folgen in M2 (je ein eigener Schritt)
1. Notieren statt automatischer Einträge (dieser ADR)
2. **Wiederbesuch frischt auf:** Kommt der Spieler auf 3 m (waagerecht) an die gespeicherte Position eines Eintrags, wird dessen Tinte wieder frisch (1). Ein Besuch zählt beim Hineingehen in den Umkreis: Wer stehen bleibt, frischt nicht ständig auf; wer geht und wiederkommt, schon. Auch ganz verblasste Einträge werden am Ort wieder lesbar („der Ort erinnert“), und es zählt der Ort, nicht der Gegenstand: Ein gegessener Apfel ist weg, sein Platz bleibt. Der Server veröffentlicht `core:journal_entry_refreshed`, der Client zeigt „Erinnerung aufgefrischt · Ort“.
3. **Nicht Notiertes driftet:** Platzierungen mit `drift_radius` (Pack, 0–30 m, ohne Angabe fest) dürfen sich verschieben. Alle 4 Spielstunden bekommt jede eine Chance von 50 %, sich innerhalb ihres Radius um den **Ursprungsort** zu verschieben (sie wandert also nicht immer weiter weg). Sie bleibt, wo sie ist, wenn
   - irgendein Spieler einen **lesbaren** Eintrag (Tinte > 0) mit ihr als Quelle hat, oder
   - irgendein Spieler sie **sehen** könnte: näher als 6 m, oder bis 60 m und höchstens 65° neben der Blickrichtung. Das Gelände verdeckt dabei nichts; die Regel ist absichtlich vorsichtig.

   Der neue Ort muss ebenfalls außer Sicht, im Tal und nicht steiler als 45° sein. Der Zufall kommt aus Seed, Platzierung und Nummer des Durchgangs, ist also wiederholbar. Der Server veröffentlicht `core:world_item_drifted`. Der Drift-Radius bleibt im Server; der Client erfährt nicht, was wandern kann. **Einträge ändern sich nie:** Das Tagebuch zeigt weiter den alten Ort, verändert hat sich die Welt.

## Konsequenzen
- `journal_on_eat` schreibt nicht mehr von selbst; ADR-007 gilt für Verblassen und Ansicht weiter.
- Für Mehrspieler später: Ob etwas „notiert“ ist, hängt vom Tagebuch ab, die Welt ist aber gemeinsam. Vorschlag für dann: Eine Platzierung bleibt, solange irgendein Spieler sie lesbar notiert hat.
- Neu prüfen: wenn Momente auch aus Pack-Skripten kommen sollen oder freie Notizen (Option C) gewünscht sind.
