# ADR-001: Basisspiel als Addon über eine versionierte API

Status: vorgeschlagen
Datum: 2026-11-26

## Kontext

Pale Ink soll über Jahre wachsen. Geschichten, Gegenstände, Pflanzen und Tiere sollen als Addons dazukommen, auch von anderen. Ohne Addons darf die Welt trotzdem nicht leer sein.

**Qualitäten (priorisiert)**
1. Erweiterbarkeit: Neue Inhalte kommen ohne Änderung am Kern dazu.
2. Stabilität: Addons gehen bei Updates nicht ständig kaputt.
3. Einfachheit: Ein Einzelentwickler mit wenig Zeit muss das pflegen können.

**Constraints**
- Einzelentwickler, wenig Zeit, arbeitet mit KI-Unterstützung.
- Engine: Godot 4 (Kandidat).
- Einzelspieler zuerst, Multiplayer später.
- Nicht-Ziel: keine Kampf-Bausteine, auch nicht in Addons.

## Optionen

**A) Basisspiel fest eingebaut, Addon-API später**
- \+ am Anfang am schnellsten
- − API wird später an fertigen Code angeflanscht, oft unvollständig
- − Addons sind Bürger zweiter Klasse, das Basisspiel kann mehr als sie

**B) Basisspiel als Addon über dieselbe API (gewählt)**
- \+ Welt ist nie leer, das Basis-Addon liefert alle Inhalte
- \+ API wird ab Tag 1 benutzt und getestet; Lücken fallen sofort auf
- \+ fremde Addons können alles, was das Basisspiel kann
- − mehr Aufwand am Anfang
- − jede API-Entscheidung muss früh durchdacht werden

**C) Nur Skripte, keine Datenschicht**
- \+ maximale Freiheit für Addon-Autoren
- − schwer zu prüfen, zu versionieren und später abzusichern
- − Inhalte wie Gegenstände oder Rezepte als Code sind unnötig kompliziert

## Entscheidung

Wir wählen **B**, weil Erweiterbarkeit die wichtigste Qualität ist und eine API nur stabil wird, wenn sie wirklich benutzt wird. Das Basisspiel heißt intern `pale-ink`, liegt in `packs/pale-ink/` und ist ein Addon wie jedes andere (Vorbild: Factorio mit seinem Mod „base“).

**API v1 enthält:**

| Schicht | Inhalt |
|---|---|
| Manifest | `addon.json`: Name, Version, benötigte API-Version, Abhängigkeiten |
| Daten | Gegenstände, Rezepte, Pflanzen, Tiere, Möbel als JSON-Dateien, mit Namensraum (`pale-ink:apple`) |
| Ereignisse | Tag beginnt, Gegenstand aufgehoben, Ort betreten, Tagebucheintrag geschrieben, Zustand kritisch |
| Aktionen | Dialog zeigen, Tagebucheintrag anlegen, Gegenstand geben/nehmen, Figur platzieren, Wetter setzen, Weltzustand-Flag setzen |

**Bewusst nicht in v1:**
- Weltgenerierung durch Addons (Biome, Gelände)
- eigene Oberflächen (UI) durch Addons
- Netzwerk, Multiplayer, Sandbox
- Verteilung über einen Workshop
- Schaden, Waffen, Gegner (dauerhaft ausgeschlossen)

## Sicherheit (kurz)

| Bedrohung | Szenario | Gegenmaßnahme |
|---|---|---|
| Tampering / Information Disclosure | Fremdes Addon-Skript liest oder ändert Dateien auf dem PC | Nur aus dem Addon-Ordner laden; Warnung bei fremden Addons; keine Netzwerk-Funktionen in der API |
| Denial of Service | Fehlerhaftes Addon blockiert das Spiel | Addon-Fehler abfangen und Addon deaktivieren statt abstürzen |
| Elevation of Privilege | Addon umgeht die API und greift direkt in den Kern | Im Einzelspieler akzeptiert; für Server später nur geprüfte Addons oder Sandbox |

## Konsequenzen

- **Einfacher:** neue Inhalte hinzufügen, Addons testen, Story als Paket bauen.
- **Schwerer:** Der Anfang dauert länger, weil Kern und Basis-Addon sauber getrennt sein müssen.
- **Akzeptierte Risiken:** Addon-Skripte haben im Einzelspieler volle Rechte.
- **Regel:** Ändert sich die API inkompatibel, steigt die Hauptversion; alte Addons werden mit klarer Meldung abgelehnt statt still kaputtzugehen.
- **Datenformat:** JSON, weil Godot es ohne Zusatz lesen kann (TOML bräuchte einen eigenen Parser).
- **Ordner:** Spiel-Addons liegen in `packs/`, weil Godot `addons/` für Editor-Plugins nutzt.
- **Neu prüfen:** wenn das erste fremde Addon entsteht oder Multiplayer startet.
