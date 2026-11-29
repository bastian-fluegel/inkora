# ADR-012: Tiere

Status: akzeptiert
Datum: 2026-11-29

## Kontext
M6 verlangt Tiere im Tal: Vögel, Schmetterlinge, Rehe, Hasen. Nicht verhandelbar: kein Kampf, keine Gegner. Tiere sind Inhalt (Regel 3), ihr Verhalten ist Mechanik.

**Qualitäten (priorisiert)**
1. Gewaltfrei: Tiere fliehen, nichts greift an, nichts kann verletzt werden
2. Server = Wahrheit: Wo ein Tier ist, entscheidet der Server (später wichtig für Kernregel und Mehrspieler)
3. Lebendig wirken bei wenig Rechenzeit

## Entscheidung
**Pack-Format** (`data/animals.json`), Kategorie `animals`:

| Feld | Bedeutung | Standard |
|---|---|---|
| `id`, `name`, `visual` | wie bei Pflanzen | – |
| `movement` | `ground` (läuft) oder `air` (fliegt) | – |
| `count` | wie viele im Tal, 1–60 | – |
| `speed` | gemütliches Tempo in m/s | 1 |
| `flee_speed` | Tempo auf der Flucht | 2 × speed |
| `flee_distance` | so nah darf man kommen, bevor es flieht (0 = nie) | 8 |
| `flight_height` | nur `air`: Höhe über dem Boden (min, max) | [0.5, 2] |
| `active` | `day`, `night` oder `always` | `always` |

**Verhalten im Kern** (`AnimalSystem`), Zufall aus Seed und Tier-ID:
- **Laufende Tiere** wandern zu zufälligen Zielen in der Nähe, bleiben zwischendurch stehen (grasen) und meiden zu steile Hänge und Stämme. Kommt ein Spieler näher als `flee_distance`, rennen sie von ihm weg.
- **Fliegende Tiere** gleiten in ihrer Höhe von Ziel zu Ziel; Schmetterlinge mit Flatterweg. Kommt man zu nah, weichen sie aus.
- Tiere außerhalb ihrer Zeit (`active`) ruhen und sind nicht zu sehen.

**Übertragung:** Arten kommen in der Begrüßung (Name, Grafik, Bewegungsart), aktive Tiere mit Position und Blickrichtung im Snapshot. Der Client glättet die Bewegung und animiert: Flügelschlag (Knoten `WingLeft`/`WingRight` in der Grafik), Wippen beim Laufen, Hoppeln beim Hasen.

## Konsequenzen
- Tiere werden nicht gespeichert; nach dem Laden stehen sie an neuen Plätzen. Akzeptiert, solange sie nur Leben ins Tal bringen.
- Es gibt keine Aktion „Tier“: Man kann Tiere beobachten, nicht fangen und nicht verletzen. Die API bietet dafür keine Bausteine.
- Später: notierbare Momente bei Tieren, Spuren, Tiere, die näher kommen, wenn man still steht (wie in Tuschtal).
