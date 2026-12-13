# ADR-017: HUD, Pausenmenü, mehrere Karten und Übersichtskarte

Status: akzeptiert
Datum: 2026-12-13

## Kontext
Der Retro-Look (ADR-016) steht. Bastian hat die Vorschau `docs/look/retro-test.html` als Arbeitsgrundlage bestätigt und dazu Oberfläche und Kartenwechsel festgelegt.

## Entscheidung
- **HUD:** Holzleiste oben (Ortsname, Tag und Uhr, Menüknopf), Werte oben links (Essen, Trinken, Vorrat), Minikarte oben rechts, Tagebuch unten links, Kamera-Leiste unten rechts (drehen, zoomen, zentrieren).
- **Pausenmenü:** Weiterspielen, Karte, Tagebuch, Steuerung und Tipps, Neu beginnen. Die Simulation steht, solange es offen ist.
- **Mehrere Karten (Level):** Jede Karte ist eine eigene Gegend mit festen Ausgängen am Rand (Weg mit Wegweiser). Am Rand im Korridor folgt eine kurze Abblende, dann steht die Figur am Gegenstück der Nachbarkarte. Zustand pro Karte (z. B. gesammelte Äpfel) bleibt erhalten.
- **Übersichtskarte:** Draufsicht der aktuellen Karte mit Figur, Personen und beschrifteten Ausgängen; darunter das Netz der Gegenden, unbesuchte als „???“.
- Notieren bleibt freiwillig: Angebote erscheinen als Kurzmeldung mit Knopf „Notieren“.

## Konsequenzen
- Der Server kennt Karten als getrennte Weltteile mit Übergängen; der Client lädt pro Karte nur deren Darstellung.
- Kartenwechsel braucht einen eigenen Ereignistyp in der API (`map_changed`).
- Godot-Umsetzung folgt im Umbau-Meilenstein.
