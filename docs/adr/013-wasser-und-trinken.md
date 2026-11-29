# ADR-013: Wasser und Trinken

Status: akzeptiert
Datum: 2026-11-29

## Kontext
M6 verlangt Wasser, an dem man trinken kann. Die Vision nennt Trinken als Grundbedürfnis. Gelände und Talform gehören dem Kern (ADR-009, „Weltgenerierung durch Addons“ ist nicht jetzt); was Trinken bewirkt, ist Inhalt.

## Entscheidung
**Der Teich gehört zum Gelände** (`ValleyTerrain`): eine flache Mulde im Talboden mit fester Wasserhöhe. `water_depth(x, z)` sagt, wie tief es an einer Stelle ist (0 = trocken).
- Die Figur kann am Ufer waten, aber nicht tiefer als 0,9 m hinein.
- Tiere, Pflanzen und wandernde Äpfel meiden das Wasser.

**Was Trinken bewirkt, kommt aus dem Pack** (`data/water.json`, Kategorie `water`):

| Feld | Bedeutung |
|---|---|
| `id`, `name` | z. B. `inkora:drink`, „Trinken“ (Beschriftung des Knopfs) |
| `satisfies` | Bedürfnis-ID → Menge, wie bei Gegenständen |
| `place` | Ortsname fürs Tagebuch, z. B. „am Teich“ (optional) |
| `journal_on_use` | Tagebuchtext; beim ersten Trinken wird der Moment zum Notieren angeboten (optional) |

**Interaktion** wie bei Gegenständen (ADR-006): Der Client zeigt „Trinken [E]“, wenn der Blick in Reichweite aufs Wasser fällt, und schickt das Ziel `core:water`. Der Server prüft selbst, ob vor der Figur (in Blickrichtung, bis 2,5 m) Wasser ist, füllt die Bedürfnisse auf und veröffentlicht `core:water_used`.

**Bedürfnis** `inkora:thirst` („Trinken“) im Pack, mit Farbe und Warnsatz wie „Essen“.

## Konsequenzen
- Der Teich liegt fest im Tal. Bäche, mehrere Gewässer oder Wasser aus Packs sind offen.
- Die Wasserfläche ist ein eigenes Material im Aquarell-Stil (Lasur in Indigo, wandernde Pigmentflecken), ohne Spiegelung und ohne Bildschirm-Effekte (ADR-003).
- Bestehende Spielstände bleiben gültig; wer am Ort des Teichs gespeichert hat, steht danach im flachen Wasser.

## Bezug zur Kernregel
Trinken ist eine bewusste Handlung wie Essen (ADR-008): Beim ersten Trinken bietet der Server den Moment „Getrunken · am Teich“ zum Notieren an, einmal pro Spieler. Wer ihn notiert, hat einen Eintrag mit dem Ort am Wasser; ein späterer Besuch dort frischt seine Tinte auf. Das Wasser selbst wandert nicht. Es ist der feste Punkt im Tal, an dem man sich erinnern kann.
