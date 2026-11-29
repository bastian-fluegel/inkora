# ADR-014: Geräusche

Status: akzeptiert
Datum: 2026-11-29

## Kontext
M6 verlangt, dass das Tal zu hören ist: Wind, Vögel, Schritte, Wasser. Bisher gibt es kein Audio. Klänge sind Inhalt (ADR-001), wann etwas erklingt, ist Wahrnehmung im Client (Regel 1). Der Server weiß nichts von Klängen.

## Entscheidung
**Der Kern kennt nur Rollen, die Klänge kommen aus dem Pack** (`data/sounds.json`, Kategorie `sounds`):

| Feld | Bedeutung |
|---|---|
| `id` | z. B. `inkora:wind` |
| `file` | Klangdatei im eigenen Pack (`.wav` oder `.ogg`) |
| `role` | `ambient` (Dauerklang überall), `water` (Dauerklang am Wasser), `steps` (Schritt an Land), `steps_water` (Schritt im Wasser) |
| `time` | nur `ambient`: `always` (Standard), `day` oder `night` |
| `volume_db` | Lautstärke −40 bis +6 dB, Standard 0 |

Mehrere Einträge mit derselben Schritt-Rolle sind Varianten; der Client wechselt zufällig zwischen ihnen. Dauerklänge werden nahtlos geschleift.

**Tierrufe** stehen beim Tier in `animals.json`: `call` (Klangdatei im Pack, optional) und `call_every` (mittlerer Abstand in Sekunden, Standard 10). Ein Tier ruft nur, solange es im Tal ist; Vögel also nur am Tag.

**Im Client** spielt eine Klanglandschaft (`client/view/sound_scape.gd`):
- Wind ohne Richtung, in langsamen Böen lauter und leiser,
- Grillen oder andere Nachtklänge, überblendet nach der Tageszeit,
- das Wasser als Klangquelle an der Teichmitte, leiser mit der Entfernung,
- Schritte nach zurückgelegter Strecke, im Wasser anders als an Land,
- Tierrufe am Ort des Tiers.

**Lautstärke** stellt der Spieler im Pausenmenü ein (0–100 %), gespeichert in `user://settings.cfg`. Bei 0 ist alles still.

**Die Klänge des Basisspiels** sind synthetisch erzeugt (gefiltertes Rauschen, Sinus-Zirpen), keine Aufnahmen aus fremden Quellen. Sie dürfen später durch bessere ersetzt werden, ohne Logik zu ändern (Regel 9).

## Konsequenzen
- Neue Rollen (Regen, Höhle) brauchen eine Erweiterung der API, keine Hauptversion: unbekannte Rollen lehnt der Loader mit klarer Meldung ab.
- Die Klänge sind schlicht. Das Tal klingt nach Skizze, nicht nach Feldaufnahme.
- Kein Hall, keine Effekte auf dem Bus; das hält Compatibility und Mobile einfach.
