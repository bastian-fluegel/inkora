# ADR-010: Speichern

Status: akzeptiert
Datum: 2026-11-28

## Kontext
Bisher geht beim Beenden alles verloren: Tagebuch, Bedürfnisse, gegessene und gewanderte Äpfel. Die Vision nennt Speichern als nächsten Schritt. Die Grundlage ist da: Aller Zustand liegt im Server (ADR-004), Gelände, Pflanzen und Drift sind aus dem Seed wiederholbar.

**Qualitäten (priorisiert)**
1. Kein Datenverlust: ein Absturz beim Schreiben darf den alten Stand nicht zerstören
2. Ehrlich bei Problemen: kaputte oder zu neue Spielstände werden nie still überschrieben
3. Lesbar und prüfbar: JSON wie alle Datendateien (CLAUDE.md)

## Optionen
**A) Der Server schreibt einen JSON-Spielstand (gewählt)**
- \+ Wahrheit und Speichern an einem Ort; später derselbe Weg für einen echten Server
- \+ lesbar, versionierbar, leicht zu testen
- − Vektoren müssen in Listen umgewandelt werden

**B) Godot-Ressourcen (`.tres`) oder `store_var`**
- \+ weniger Umwandlung
- − schwer lesbar, an Godot-Interna gebunden, `.tres` kann beim Laden Code ausführen

## Entscheidung
**Ort:** `user://saves/default.json` (ein Spielstand). **Format** mit `format_version` 1:

| Teil | Inhalt |
|---|---|
| Kopf | `format_version`, `api_version`, geladene Packs mit Versionen, Zeitpunkt |
| Welt | `world_seed`, `game_hours`, `drift_rounds`, `next_drift_at`, Platzierungen (vorhanden ja/nein, Position, Zahl der Verschiebungen) |
| Spieler | Profil `local`: Position, Blickrichtung, Bedürfnisse, Tagebuch, schon angebotene Momente, nächste Angebots-ID |

Nicht gespeichert wird, was sich ableiten lässt oder flüchtig ist: Gelände, Pflanzen (aus Seed und Packs), das laufende Notier-Angebot, Geschwindigkeit.

**Schreiben:** erst in `default.json.tmp`, dann umbenennen. So bleibt bei einem Absturz der alte Stand ganz.

**Wann:** automatisch alle 120 Sekunden Spielzeit (gezählt im Server-Takt, also nicht im Pausenmenü), beim „Spiel beenden“ im Pausenmenü und beim Schließen des Fensters. Der Client bittet über die `ServerConnection` darum (`request_save`), er schreibt nie selbst.

**Laden:** beim Start, nach dem Laden der Packs. Der erste Spieler bekommt das Profil `local` (Einzelspieler; im Mehrspieler später ein Profil pro Konto).

**Packs ändern sich:** Platzierungen im Spielstand, die es im Pack nicht mehr gibt, werden übersprungen. Neue Platzierungen aus dem Pack erscheinen an ihrem Ursprungsort. Bedürfnisse ebenso: unbekannte fallen weg, neue beginnen beim Startwert.

**Probleme:** Ist die Datei kaputt oder `format_version` neuer als das Spiel, wird sie nach `default.json.broken-<Zeit>` verschoben (nie gelöscht), das Spiel beginnt neu, und der Client zeigt eine Meldung.

**Neues Spiel:** im Pausenmenü mit Rückfrage. Der alte Stand wird ebenfalls beiseitegelegt (`default.json.old-<Zeit>`), nicht gelöscht.

## Konsequenzen
- Jede neue Art von Server-Zustand muss bewusst ins Format (oder bewusst nicht). Inkompatible Änderungen erhöhen `format_version` und brauchen eine Umwandlung alter Stände.
- Pflanzen hängen vom Pack ab: Ändert sich eine Streuregel, stehen Bäume nach dem Laden woanders. Akzeptiert, solange Pflanzen fest sind (ADR-009).
- Neu prüfen: mit mehreren Spielständen, Mehrspieler oder wenn Pflanzen veränderbar werden.
