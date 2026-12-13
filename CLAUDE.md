# CLAUDE.md – Inkora

Diese Datei liest jede Claude-Code-Sitzung beim Start. Sie hält fest, was entschieden ist. Vision: `docs/VISION.md`. Entscheidungen: `docs/adr/`.

## Arbeitsweise mit Bastian
- Sprache: Deutsch, Du-Form. Ton ruhig, warm, direkt.
- Antwort zuerst, Rückfragen selten und höchstens eine auf einmal.
- Bei Entscheidungen: abwägen, klare Tendenz nennen, eine hilfreiche Gegenfrage.
- Ehrlich sagen, was wackelt oder ungetestet ist. Nichts erfinden, keine erfundenen Godot-Funktionen; im Zweifel auf die Godot-Doku verweisen.
- Struktur hilft: Listen, Tabellen, kurze Abschnitte.
- „Ganz oder gar nicht“: Ein Feature wird vollständig gebaut, nicht als halber Platzhalter.
- Kleine Schritte, jeder mit „Fertig, wenn …“. Wichtige Entscheidungen bekommen ein ADR.

## Das Spiel in einem Satz
Inkora ist ein gewaltfreies Überlebensspiel im Retro-Würfel-Look (schräg von oben, Anmutung wie das alte Age of Empires, ADR-016), das Fragen stellt statt Antworten zu geben: über Erinnerung, Vergänglichkeit und Wahrheit. Kernregel: **Was der Spieler nicht in sein Tagebuch schreibt, kann sich verändern.**

## Nicht verhandelbar
- Kein Kampf, keine Waffen, keine Gegner, keine Monster. Die API bietet dafür keine Bausteine an.
- Keine Moral-Leiste (kein Gut/Böse-Wert).
- Die Bedienoberfläche lügt nie. Verzerrt wird nur die Welt.

## Leitstern (ADR-015) – vor jeder Aufgabe lesen
Inkora steht auf vier Säulen. Alles andere dient ihnen.
- **Tagebuch = Selbstbild:** Der Spieler wählt, was er notiert, darf weglassen, Tinte verblasst.
- **Chronik = Wahrheit:** Der Server hält pro Spieler fest, was wirklich geschah. Tatsachen, keine Bewertung, unveränderlich, im Spiel unsichtbar.
- **Dilemma = Brücke:** Eigenes Überleben und das anderer kollidieren. Keine richtige Antwort, jede Wahl kostet etwas, Folgen oft verzögert.
- **Spiegel = Ende eines Zyklus:** Tagebuch und Chronik nebeneinander, ohne Kommentar.

Regeln: Spieltexte werten nie. Kein Moralwert, nichts wird zu gut/böse zusammengerechnet. Folgen zeigen sich in der Welt, nicht als Meldung. Der Spiegel zeigt, er urteilt nicht. Das Vergessen betrifft vor allem Menschen und Taten (Versprechen, Begegnungen), nicht nur Dinge.

**Prüffrage für jeden Meilenstein und jedes Feature:** „Dient das einem Dilemma, seinen Folgen oder dem Spiegel?“ Wenn nicht, wartet es. Bis M7 und M8 stehen, gilt ein Feature-Stopp für Breite (keine neuen Tiere, Pflanzen, Effekte).

## Technik
- Godot 4, **GDScript** (ADR-002). Statische Typen verwenden (`var hunger: float`).
- Renderer **Compatibility** (ADR-003): kein volumetrischer Nebel, keine Bildschirm-Effekte.
- Bezeichner nach dem GDScript-Styleguide auf Englisch (`snake_case`, Klassen `PascalCase`), Kommentare und Spieltexte auf Deutsch.
- Datendateien als JSON.

## Architektur-Regeln
1. **Server = Wahrheit, Client = Wahrnehmung.** Auch der Einzelspieler läuft über einen eingebauten lokalen Server. Der Client schickt nur Eingaben und zeigt Zustand.
2. **Gemeinsamer Simulationscode** liegt in `core/` und hängt nicht von Darstellung oder Szenen ab.
3. **Das Basisspiel ist selbst ein Addon** (ADR-001): Alle Inhalte kommen aus `packs/inkora/` über dieselbe API wie fremde Addons. Der Kern enthält keine Inhalte.
4. **Namensräume:** jede ID als `pack:name`, z. B. `inkora:apple`.
5. **API ist versioniert.** Inkompatible Änderung = neue Hauptversion. Alte Addons werden mit klarer Meldung abgelehnt.
6. **Zustand pro Spieler:** Story-Fortschritt und Tagebuch gehören zum Spieler, nie global.
7. **Wahrnehmungsfilter** im Client (`client/perception/`), getrennt von der Wahrheit im Server.
8. **Eingaben nur über Aktionen** der Godot Input Map (`interact`, `journal` …), nie direkt über Tasten. So bleibt Mobile möglich.
9. **Austauschbare Darstellung:** Jedes Objekt verweist auf eine Grafik, die getauscht werden kann, ohne Logik zu ändern.
10. **Keine Geheimnisse im Client** (keine Schlüssel, Passwörter).

Achtung: Godot nutzt den Ordner `addons/` für Editor-Plugins. Spiel-Addons liegen deshalb in `packs/`.

## Ordner
| Ordner | Inhalt |
|---|---|
| `core/api` | öffentliche Addon-API (Ereignisse, Aktionen) |
| `core/registry` | Registry für Gegenstände, Rezepte, Pflanzen, Tiere |
| `core/events` | Ereignis-Bus |
| `core/world` | Weltzustand: Seed + Änderungen |
| `core/journal` | Tagebuch, Verblassen, Erinnerung |
| `core/protocol` | Nachrichten zwischen Client und Server (Eingaben, Snapshots), ADR-004 |
| `server/` | lokaler Server, führt die Simulation aus |
| `client/view` | Szenen, Kamera, Shader |
| `client/perception` | Wahrnehmungsfilter |
| `client/ui` | Oberfläche |
| `client/input` | Eingabe über Aktionen |
| `packs/inkora` | das Basisspiel als Addon |
| `tests/` | Tests |

## Stil (ADR-016, ersetzt den Aquarell-Stil)
- **Würfelwelt:** Gelände aus 0,5-m-Würfeln, Dinge aus 0,25-m-Würfeln. Volle Farben in erdigen Tönen, volle Auflösung, flache Flächen, eine Sonne mit Schatten.
- **Kamera:** orthografisch, Neigung fest 30°, drehbar nur in 45°-Schritten, Zoom stufenlos, Karte verschiebbar, Knopf zum Zentrieren auf die Figur. Kamera rastet aufs Pixelraster ein.
- **Steuerung:** Boden antippen = hinlaufen; Figur oder Gegenstand antippen = hinlaufen und damit umgehen. Der Client schickt nur das Ziel, der Server sucht den Weg (A*).
- **Oberfläche:** Holz, Goldrand, Pergament für Dialoge. Texte immer scharf in voller Auflösung.
- Vorbild und Referenz: `docs/look/retro-test.html` (Look-Test, im Browser öffnen).
- **Lesbarkeit vor Kunst.** Kein verschwommenes Post-Processing.

## Aktueller Meilenstein: M1 „Ein Apfel über die API“
Fertig, wenn:
- [ ] man in First-Person durch ein kleines Tal läuft
- [ ] ein Wert sinkt mit der Zeit (Hunger)
- [ ] ein Apfel aus `packs/inkora` über die API registriert, gefunden und gegessen wird
- [ ] ein Tagebucheintrag entsteht und mit der Zeit verblasst
- [ ] der Kern enthält keine einzige Inhaltsdefinition

## Nächster Meilenstein: M2 „Was du aufschreibst“ (ADR-008)
Fertig, wenn:
- [ ] Einträge entstehen nur, wenn der Spieler einen angebotenen Moment bewusst notiert (Aktion `note`)
- [ ] ein Besuch am Ort eines Eintrags dessen Tinte auffrischt
- [ ] nicht notierte Platzierungen sich mit der Zeit verschieben, notierte bleiben
- [ ] die Oberfläche dabei nie lügt: Einträge bleiben, wie sie geschrieben wurden

## Danach: M3 „Ein Tal, das man sehen will“ (Stil zuerst, Entscheidung Bastian 2026-11-28)
Reihenfolge abweichend von der Vision: M3 kommt vor dem Speichern. Erst der Stil, dann die Fülle.
Fertig, wenn:
- [ ] Gelände und Gegenstände im Aquarell-Stil erscheinen (Papier, Pigmentflecken, kühle Schatten, Tusche-Konturen, Nebel ins Papier), lesbar und ohne verschwommenes Post-Processing
- [ ] die Stärke der Effekte sich abschwächen lässt
- [ ] Pflanzen (Bäume, Büsche) über die API aus `packs/inkora` kommen, mit einfacher Kollision
- [ ] die Ferne nicht mehr ausgewaschen wirkt

## Danach: M4 „Was bleibt“ (Speichern, ADR-010)
Fertig, wenn:
- [ ] Welt (Spielzeit, gegessene und gewanderte Äpfel) und Spieler (Position, Bedürfnisse, Tagebuch) das Beenden überleben
- [ ] automatisch gespeichert wird und beim Beenden oder Schließen des Fensters nichts verloren geht
- [ ] kaputte oder zu neue Spielstände nie überschrieben werden und es eine klare Meldung gibt
- [ ] man im Pausenmenü ein neues Spiel beginnen kann, mit Rückfrage

## Danach: M5 „Ein Skizzenbuch zum Anfassen“ (Oberfläche nach dem Vorbild Tuschtal)
Fertig, wenn:
- [ ] HUD, Menüs und Fenster im Tuschtal-Stil erscheinen (Caveat und Patrick Hand, handgezeichnete Ränder, Papier und Tusche)
- [ ] es einen richtigen Pausenbildschirm gibt (Weiterspielen, Steuerung und Tipps, Einstellungen, Neues Spiel, Zum Titelbildschirm, Speichern und beenden)
- [ ] das Tagebuch sich zurücknimmt: Notieren ist ein kleiner Nebenknopf, kein Kasten mitten im Bild
- [ ] es einen Titel- und einen Ladebildschirm gibt

## Danach: M6 „Das Tal lebt“ (Entscheidung Bastian 2026-11-29: mehr Leben, Objekte, dass etwas los ist)
Reihenfolge: Wind, mehr Dinge im Tal, Tag und Nacht, Tiere, Wasser und Trinken, Geräusche.
Fertig, wenn:
- [ ] sich Bäume, Büsche und Gräser im Wind bewegen, mit Böen
- [ ] Gräser, Blumen, Felsen und Totholz im Tal liegen (über die Streu-API aus dem Pack)
- [ ] Tag und Nacht wechseln und die Uhr dazu passt
- [ ] Tiere im Tal leben (Vögel, Schmetterlinge, Rehe, Hasen), gewaltfrei: sie fliehen, nichts greift an
- [ ] es Wasser gibt, an dem man trinken kann
- [ ] das Tal zu hören ist (Wind, Vögel, Schritte, Wasser)

## Als Nächstes (Leitstern, ADR-015)
**Zuerst: Umbau auf den Retro-Look (ADR-016)** – Fertig, wenn:
- [ ] Gelände, Pflanzen, Gegenstände und Figuren aus Würfeln erscheinen wie im Look-Test
- [ ] die Kamera wie in ADR-016 funktioniert (30°, 45°-Schritte, Zoom, Verschieben, Zentrieren)
- [ ] Tippen auf den Boden die Figur hinlaufen lässt, Wegsuche im Server
- [ ] die Drift-Regel „außer Sicht“ den Bildausschnitt der Kamera nutzt
- [ ] die Oberfläche auf Holz, Gold und Pergament umgestellt ist
- [ ] HUD, Pausenmenü, Kartenwechsel über Ausgänge und Übersichtskarte wie in ADR-017 und im Look-Test

**M7 „Das erste Dilemma“** – ein vollständiger Durchstich mit einer Figur und knappen Gütern. Fertig, wenn:
- [ ] eine Figur im Tal lebt, die auf Hilfe angewiesen ist (Daten aus dem Pack)
- [ ] der Spieler vor einer Wahl ohne richtige Antwort steht (z. B. teilen, behalten, die Wahrheit verschweigen)
- [ ] die Folgen sich verzögert in der Welt zeigen, ohne wertenden Text
- [ ] der Server jede Entscheidung als Tatsache in der Chronik festhält, unsichtbar für den Client
- [ ] ein Versprechen notiert werden kann und sonst in der Erinnerung verblasst

**M8 „Der Spiegel“** – Fertig, wenn:
- [ ] ein Zyklus endet (Zeitpunkt per ADR)
- [ ] Tagebuch und Chronik nebeneinander erscheinen, ohne Kommentar, Zahlen oder Etiketten
- [ ] es danach im freien Modus weitergeht

Danach: Story-API für Packs (so groß, wie M7/M8 sie gebraucht haben), dann „Müde und kalt“ (Energie, Schlaf, Wärme, Wahrnehmung bei Erschöpfung).

## Oberfläche (M5)
- Vorbild ist Tuschtal (github.com/bastian-fluegel/tuschtal, `index.html` und `js/ui.js`): Werte oben links, Menü und Uhr oben rechts, Aktionen unten rechts, Kurzmeldungen unten mittig.
- Ein gemeinsames Theme: `client/ui/theme/inkora_theme.gd` (Typ-Varianten MainButton, HudButton, Title, Heading, Sub, KeyCap, HudText, Count, Card, HudCard, Toast, StatBar). Keine eigenen Farben in einzelnen Fenstern.
- Jedes Fenster setzt `theme = InkoraTheme.get_theme()` in `_ready`, **bevor** es etwas baut (HandButtons lesen ihre Ränder beim Aufbau).
- Knöpfe mit Tasten-Hinweis: `HandButton` (`client/ui/widgets/`), Tastennamen immer über `InputHints.key_for` aus der Input Map.
- Schriften nicht per preload-Konstante halten (Warnungen beim Beenden), sondern über `InkoraTheme.body_font()` / `hand_font()`.

## Nicht jetzt
Multiplayer, Weltgenerierung durch Addons (Gelände, Talform, Biome; Pflanzen nach Regeln streuen ist erlaubt, ADR-009), Addon-Oberflächen, Sandbox, Workshop, Mobile-Export (Tippen-Steuerung gehört aber schon jetzt dazu, ADR-016).
