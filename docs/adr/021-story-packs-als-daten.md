# ADR-021: Geschichten als Daten (Story-Packs v1), PWA als Hauptlinie
Status: akzeptiert
Datum: 2026-12-13

## Kontext
Der PWA-Prototyp war eine einzige Datei: Karten, Figuren, Dialoge, Szenen und Regeln waren fest im Code verdrahtet. Jede neue Geschichte hätte bedeutet, Code umzuschreiben. Bastian will Geschichten aus **mehreren miteinander verbundenen Karten** bauen, auf denen **Figuren, Objekte, Dialoge und Aufgaben** liegen, und das als Daten („db“), nicht als Code. Die Weiterentwicklung läuft in der PWA (Entscheidung Bastian).

Qualitäten (Rangfolge):
1. Erzählung ohne Programmieren änderbar (Daten statt Code)
2. Nichts kaputt machen: Das bestehende Spiel muss sich genau gleich verhalten
3. Einfach bleiben: statische Dateien, kein Server nötig

Constraints: ein Entwickler, Handy als Zielgerät, Hosting als statische Dateien (Caddy/Artifact), Leitstern ADR-015 gilt weiter.

## Optionen
A) **JSON-Dateien im Pack-Ordner** (je Karte und Figur eine Datei)
 + lesbar, versionierbar in Git, offline-fähig, kein Server
 − keine Abfragen, ein Editor muss Dateien schreiben

B) **Echte Datenbank** (SQLite im Browser oder Server-DB)
 + Abfragen, später Mehrbenutzer-Editor
 − Server oder WASM-Last, schwer zu diffen, für eine Geschichte mit ~50 Datensätzen überdimensioniert

C) **Skriptsprache für Geschichten** (eigene DSL oder Lua)
 + maximal flexibel
 − Pack-Autoren müssen programmieren, schwer zu prüfen

## Entscheidung
Wir wählen **A**. „db“ bedeutet hier: Das Pack ist die Datenbank, als Ordner mit JSON-Dateien. Ein späterer Editor oder eine echte Datenbank kann dasselbe Format speichern und ausliefern.

Aufbau:
- `engine/world.js` erzeugt Karten aus Daten, `engine/core.js` deutet die Regeln, `engine/game.js` zeichnet und spielt Ton. Die Engine enthält **keine** Inhalte.
- Pack v1 (`api: 1`): `pack.json`, `maps/*.json`, `characters/*.json`, `predicates.json`, `story.json`.
- Karten verweisen über `exits` aufeinander (Seite + Zielkarte); so entsteht das Netz der Karten.
- **Bedingungen** sind kleine Objekte (`flag`, `day`, `hour`, `since`, `have`, `met`, `pred`, `any` …), **Wirkungen** ebenso (`set`, `give`, `chron`, `remember`, `decide`, `score` …). Werte, die vom Zustand abhängen, sind Auswahllisten `[{when, value}, …, {value}]`.
- Figuren tragen Aussehen, Stimme, Auftritte je Karte, Dialoge (intro/offer/dilemma/chat) und ihre Stimme im Spiegel.
- Szenen sind Schrittlisten (Kamera, Karte, Satz, Gehen, Ton, Wirkung, Gespräch).
- Chronik bleibt Wahrheit: Nur Wirkungen schreiben hinein, der Client zeigt sie erst im Spiegel.
- Zwei Prüfwerkzeuge gehören dazu: `tools/validate-pack.js` (Namen, Ausgänge, Erreichbarkeit) und `tools/sim-pack.js` (zufällige Durchläufe).

## Konsequenzen
- Einfacher: neue Figur, Karte, Dialog oder ein zweites Pack ohne Engine-Änderung; `?pack=<id>` wählt die Geschichte.
- Schwerer: Die Bedingungssprache ist bewusst klein. Was sie nicht ausdrücken kann, braucht eine neue Engine-Funktion und damit eine API-Version.
- Nachgewiesen: 105 Karten blockgleich mit der alten Fassung, 400 Vergleichsdurchläufe alte gegen neue Logik ohne Abweichung, Mutationstest schlägt an, drei vollständige Durchläufe der Oberfläche im Browser ohne Fehler.
- Risiko: Die Darstellung wurde nur ohne echte Grafik getestet (Platzhalter für three.js). Sichtprüfung auf dem Handy steht aus.
- Spielstände von vor ADR-021 werden nicht geladen, aber gesichert (Speicherversion 4).
- Neu prüfen, wenn ein zweites Pack an Grenzen der Bedingungssprache stößt oder ein Editor gebaut wird.
- Godot ist damit nicht aufgegeben, aber nachrangig: Ein Godot-Client könnte später dieselben Packs abspielen.
