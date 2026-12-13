# Inkora – Fünf Tage im Tal (PWA-Prototyp)

Spielbares Handyspiel im Browser und seit ADR-021 die Hauptlinie von Inkora. **Nicht Teil des Godot-Projekts** (`prototyp/.gdignore`).

## Aufbau (ADR-021): Engine + Story-Pack
Die Engine kennt keine Geschichte. Alles Erzählte steckt als Daten im Pack.

| Ordner/Datei | Inhalt |
|---|---|
| `engine/world.js` | baut eine Karte aus ihren Daten (Gelände, Teich, Hütten, Bäume, Gegenstände, Tiere) |
| `engine/core.js` | Regeln: Zustand, Bedingungen, Wirkungen, Dialoge, Erinnerung, Schlaf, Spiegel |
| `engine/game.js` | Darstellung, Ton, Oberfläche; lädt das Pack |
| `packs/<id>/pack.json` | Name, Start, Tageszyklus, Gegenstände, Bedürfnisse, Feuer, HUD, Einführung |
| `packs/<id>/maps/*.json` | eine Datei je Karte: Gelände, Ausgänge zu anderen Karten, Objekte, Erstbesuch |
| `packs/<id>/characters/*.json` | eine Datei je Figur: Aussehen, Stimme, wo sie wann steht, Dialoge, was sie im Spiegel sagt |
| `packs/<id>/predicates.json` | benannte Bedingungen, z. B. `lioSick` |
| `packs/<id>/story.json` | Szenen, Auslöser, Nacht- und Morgenregeln, Träume, Epilog |
| `packs/<id>/book.json` | Buch „Mehr erfahren“: die Philosophie hinter jeder Wahl, öffnet sich erst nach dem Zyklus (ADR-022) |
| `tools/validate-pack.js` | prüft ein Pack (unbekannte Namen, Ausgänge ohne Rückweg, unerreichbare Plätze) |
| `tools/sim-pack.js` | spielt ein Pack hunderte Male zufällig durch |

Ein anderes Pack startet man mit `index.html?pack=<id>`.

```
node tools/validate-pack.js packs/inkora
node tools/sim-pack.js packs/inkora 500
```

## Inhalt
- Drei Karten (Dorf am Hang, Alter Wald, Seeufer), Retro-Look nach ADR-016, HUD und Karten nach ADR-017
- Zyklus: 5 Tage, ab Tag 5 Schnee (1 Spielstunde = 12 s), Schlafen ab 19 Uhr an der eigenen Hütte; danach der Spiegel, dann freier Modus
- Essen und Trinken, Äpfel wachsen jeden Morgen nach
- Ton komplett per WebAudio erzeugt: Musik je Gegend, Wind, Vögel, Grillen, Wasser, Schafe, Schritte
- Speichern in `localStorage`; kaputte oder zu neue Stände werden nie überschrieben

## Die Dilemmata (sieben Entscheidungen)
| # | Wer | Frage | Wahlmöglichkeiten |
|---|---|---|---|
| 1 | Mara | Drei Äpfel für den Winter? | drei / einen / „habe selbst kaum etwas“ |
| 2 | Tomas | Lamm behalten für die kranke Tochter, schweigen? | versprechen / kein Versprechen / Äpfel tauschen, Lamm zurück |
| 3 | Bero | Hast du mein Lamm gesehen? | Wahrheit / „Nein“ / „Frag Tomas“ |
| 4 | Quelle | Wasser für das Dorf oder den Wald? | umleiten / halb / lassen |
| 5 | Der Fremde (Tag 3, abends) | Obdach trotz Fiebergerücht? | Hütte / Decke geben / wegschicken |
| 6 | Lio | Kaputter Holzvogel | so geben / reparieren (2 h) / „nicht gefunden“ |
| 7 | Mara und Tomas (ab Tag 4) | Botschaft mit Geheimnis | Wahrheit / nur die Botschaft / „es geht ihr gut“ |

Folgen zeigen sich verzögert in der Welt (Rauch, wer wo steht, Teichgröße, Rehe), nie als Wertung. Jede Entscheidung landet als Tatsache in der Chronik.

## Erinnerung statt Notizen (ADR-018)
Die Figur merkt sich alles selbst, in der freundlicheren Fassung. Erinnerungen verblassen über Nacht und werden vage; Personen oder Orte wiederzusehen holt sie zurück. Der Spiegel zeigt Erinnerung und Chronik nebeneinander.

## Fallhöhe und Spiegel (ADR-019)
- Am Morgen von Tag 5 zeigen sich Schicksale: Mara (wohlauf, schwach oder fort), Ena (wohlauf oder bettlägerig), Lio (krank, wenn der Fremde im Dorf schlief; sucht im Schnee, wenn sie ihren Vogel nicht bekam).
- Wer zu lange hungert oder dürstet, bricht zusammen und wacht in der Hütte auf.
- Erst kennenlernen, dann bitten: Lio läuft dir am ersten Tag hinterher, Mara erzählt von Tomas, Tomas zeigt dir Ena.
- Namen verblassen: Wen du drei Nächte nicht gesehen hast, der heißt wieder „die alte Frau“, „der Fischer“ …
- Der Spiegel deckt Zeile für Zeile auf: Erinnerung neben Tatsache, danach „Im Schnee“ und, falls du Lio die Muscheln gebracht hast, ihr Bild.

## Die Sicht der anderen, Zielkonflikte, deine Geschichte (ADR-020)
- Der Spiegel endet mit „Wie sie dich erinnern“: ein Satz je Figur in ihrer Stimme. Wer fort ist, schweigt.
- Tag 3, 17 Uhr: Lio läuft in den Wald, gleichzeitig kommt der Fremde. Ihn aufzunehmen (2 h) und Lio zu finden (bis 19 Uhr) geht nicht zusammen.
- Du trägst einen ungeöffneten Brief deiner Schwester Jona. Traumfetzen jeden Morgen, Entscheidung in der letzten Nacht, Abschnitt „Du“ im Spiegel.

## Zwischenszenen
- Jeder Dialog ist eine kleine Szene: Kinobalken, Kamera fährt heran, Text erscheint Buchstabe für Buchstabe mit eigener Stimme je Figur (WebAudio), Pixel-Porträt.
- Szenen bei: Spielbeginn (Mara kommt an deine Tür), jedem Morgen (Tag, Countdown, Stimmungszeile), erster Ankunft in Wald und am See, dem Fremden auf dem Südweg, Tomas’ Besuch bei Mara, dem Blick aufs Lamm, der Quelle und dem umgeleiteten Wasser, dem ersten Schnee (Kamerafahrt zu Maras Hütte und Lio) und dem Übergang zum Spiegel.
- Antippen geht weiter, „Überspringen“ springt bis zur nächsten Entscheidung. In den Einstellungen abschaltbar.

## Umwelt und Nebenaufgaben
- **Feuer:** Jede Nacht braucht es Äste (Tag 1: 1, Tag 2–3: 2, Tag 4–5: 3). Ohne Feuer: kalte Nacht, Husten (langsamer, mehr Durst).
- **Sammeln:** Äste (vor allem im Wald), Schilf und Muscheln am See, zwei Heilkräuter im Wald (einmalig).
- **Heilkraut ist knapp:** Es reicht nicht für dich, Mara und Ena zugleich.
- **Nebenaufgaben:** Bero (Zaun, 3 Äste → Wolle, eine Ast weniger pro Nacht), Mara (Ofen, 2 Äste → Suppe), Tomas (Netz, 4 Schilf → Fundorte des Heilkrauts), Lio (3 Muscheln → ein Bild).
- **Orientierung:** „!“ über Personen mit Bitte oder Entscheidung, „?“ wenn du etwas geben kannst; „Woran du denkst“ im HUD; Schnee an Tag 5.

## Starten
Beliebigen statischen Webserver über HTTPS nutzen (Service Worker braucht HTTPS), z. B. Caddy auf dem VPS:
```
inkora.example.de {
    root * /srv/inkora
    file_server
}
```
Lokal: `python -m http.server` im Ordner `prototyp/pwa`, dann `http://localhost:8000`. Direkt als Datei (`file://`) geht es nicht mehr, weil das Pack per `fetch` geladen wird.
