# Inkora – Fünf Tage im Tal (PWA-Prototyp)

Spielbarer Handy-Prototyp im Browser. Dient als Vorlage für die Godot-Umsetzung (M7/M8): Dilemmata, Tagebuch, Chronik und Spiegel in einem vollständigen Durchlauf. **Nicht Teil des Godot-Projekts** (`prototyp/.gdignore`).

## Inhalt
- Drei Karten (Dorf am Hang, Alter Wald, Seeufer), Retro-Look nach ADR-016, HUD und Karten nach ADR-017
- Zyklus: 5 Tage (1 Spielstunde = 12 s), Schlafen ab 19 Uhr an der eigenen Hütte; danach der Spiegel, dann freier Modus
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

Folgen zeigen sich verzögert in der Welt (Rauch, wer wo steht, Teichgröße, Rehe), nie als Wertung. Jede Entscheidung landet als Tatsache in der Chronik; das Tagebuch enthält nur, was der Spieler selbst wählt (oft zwei Formulierungen zur Auswahl). Tinte verblasst über Nacht und wird am Ort des Eintrags wieder kräftig.

## Starten
Beliebigen statischen Webserver über HTTPS nutzen (Service Worker braucht HTTPS), z. B. Caddy auf dem VPS:
```
inkora.example.de {
    root * /srv/inkora
    file_server
}
```
Lokal: `python -m http.server` im Ordner `prototyp/pwa`, dann `http://localhost:8000`.
