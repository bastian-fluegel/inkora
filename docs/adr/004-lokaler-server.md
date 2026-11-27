# ADR-004: Lokaler Server – Takt, Nachrichten, Bewegung

Status: akzeptiert
Datum: 2026-11-27

## Kontext
Architektur-Regel 1 verlangt: Server = Wahrheit, Client = Wahrnehmung, auch im Einzelspieler. Mit M1 Schritt 2 bekommt das eine konkrete Form. Zu entscheiden war: Wo läuft der Server? Wie reden Client und Server miteinander? Wer rechnet die Bewegung, und womit?

**Qualitäten (priorisiert)**
1. Der Client kann den Zustand nicht verändern, nur Eingaben schicken
2. Simulation ohne Szenen testbar (headless, deterministisch)
3. Später netzwerkfähig, ohne jetzt Netzwerk zu bauen (Multiplayer ist „nicht jetzt“)

## Optionen
**A) Server im selben Prozess, Nachrichten als Dictionaries, Bewegung über das Höhenfeld (gewählt)**
- \+ kein Netzwerk, keine Ports, kein zweiter Prozess
- \+ Dictionaries sind Kopien: der Client hält nie eine Referenz auf Server-Zustand
- \+ dieselben Dictionaries lassen sich später serialisieren und verschicken
- \+ Bewegung als reine Mathematik in `core/` → deterministisch und headless testbar
- − eigene, einfache Kollision statt Physik-Engine (nur Gelände, keine Hindernisse)

**B) Server als eigener Prozess mit ENet/WebSocket**
- \+ echte Trennung von Anfang an
- − Aufwand für etwas, das M1 nicht braucht; zwei Prozesse beim Debuggen

**C) Server nutzt Godot-Physik (CharacterBody3D im eigenen Physik-Raum)**
- \+ volle Kollision mit allen Formen
- − Simulation hängt an Szenen-Knoten, schwerer zu testen, nicht deterministisch

## Entscheidung
Wir wählen **A**. Der `LocalServer` läuft als Knoten im selben Prozess und taktet mit dem Physik-Tick (60 Hz). Der Client spricht nur über eine `ServerConnection` mit ihm: `join()` und `send_input()` hin, Snapshots als Signal zurück. Alle Nachrichten sind Dictionaries. Die Bewegung rechnet `PlayerMotion` in `core/world` gegen das Höhenfeld.

## Konsequenzen
- Blickrichtung ist Eingabe: Der Client dreht die Kamera sofort und schickt den Gierwinkel mit. Der Server bewegt die Figur in diese Richtung.
- Der Client zeigt die Position interpoliert zwischen den letzten zwei Snapshots.
- Das Gelände im Client ist nur Grafik, ohne Kollision.
- Sobald es feste Hindernisse gibt (Bäume, Felsen), braucht `PlayerMotion` einfache Kollisionsformen. Dann neu prüfen, ob C sich lohnt.
- Für Netzwerk später: eine zweite `ServerConnection`, die die Dictionaries verschickt. Client und Server bleiben unverändert.
