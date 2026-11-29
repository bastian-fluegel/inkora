# ADR-011: Tag und Nacht

Status: akzeptiert
Datum: 2026-11-29

## Kontext
Das Tal steht im Dauer-Mittag, die Uhr im HUD zeigt aber Morgen, Abend und Nacht. M6 verlangt, dass Tag und Nacht wechseln. Später hängen Wärme, Schlaf und Tiere daran.

## Entscheidung
- **Die Zeit kommt vom Server** (`game_hours` im Snapshot, ADR-005/007). Eine Spielstunde dauert weiter 60 Sekunden, ein Tag also 24 Minuten. Tag 1 beginnt um 08:00.
- **Licht ist Wahrnehmung und lebt im Client** (`client/view/day_night.gd`): Sonnenstand, Licht- und Himmelsfarben, Umgebungslicht. Zwischen den Meldungen des Servers läuft die Uhr im Client weich weiter.
- **Lichtkurve mit Stützpunkten** (`DayNightCurve`): Nacht, Morgengrauen, Morgen, Tag, Abendrot, Abend. Dazwischen wird linear gemischt.
- **Sonne** geht um 6 Uhr im Osten auf, steht mittags am höchsten und geht um 18 Uhr im Westen unter. Nachts übernimmt ein schwaches, kühles Mondlicht aus der Gegenrichtung.
- **Nacht bleibt lesbar** (Lesbarkeit vor Kunst): Indigo statt Schwarz, genug Umgebungslicht, um Wege und Bäume zu erkennen.
- **Papierlicht:** Das Auslaufen ins Papier in der Ferne ist unbeleuchtet. Damit es nachts nicht weiß leuchtet, gibt es die globale Shader-Variable `paper_light` (Farbe), mit der das Papier abgedunkelt und getönt wird.

## Konsequenzen
- Der Server rechnet noch nichts mit der Tageszeit; Wärme und Schlaf kommen später und lesen dieselbe Uhr.
- Der Himmel wird höchstens viermal pro Sekunde neu eingefärbt (ein neuer Himmel kostet Rechenzeit).
- Neu prüfen: wenn Jahreszeiten oder Wetter dazukommen.
