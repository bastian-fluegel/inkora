# Inkora

Ein gewaltfreies Überlebensspiel im Skizzenbuch-Stil (Arbeitstitel). Godot 4 + GDScript.

- Vision: [docs/VISION.md](docs/VISION.md)
- Entscheidungen: [docs/adr/](docs/adr/)
- Regeln für die Arbeit mit Claude Code: [CLAUDE.md](CLAUDE.md)

## Starten
1. Godot 4 (Standardversion, nicht .NET) von godotengine.org installieren.
2. In Godot „Importieren“ bzw. „Neues Projekt“ in diesem Ordner anlegen.
3. Mit F5 startet das Spiel (`client/view/valley.tscn`): erst „Die Welt wird gemalt …“, dann der Titelbildschirm.
4. Meilenstein M1 steht in `CLAUDE.md`.

## Steuerung
| Aktion | Tastatur/Maus | Gamepad |
|---|---|---|
| Laufen | W A S D | linker Stick |
| Umschauen | Maus oder Pfeiltasten | rechter Stick |
| Springen | Leertaste | A |
| Rennen | Umschalt | linken Stick drücken |
| Interagieren (z. B. Apfel essen) | E | X |
| Moment notieren (wenn angeboten) | N | Y |
| Tagebuch öffnen / schließen | J | Back |
| Pausenmenü, in Fenstern einen Schritt zurück | Esc | Start |
| Maus wieder einfangen | Linksklick | – |

## Spielstand
Das Spiel speichert automatisch alle 2 Minuten, beim Beenden über das Pausenmenü und beim Schließen des Fensters. Der Spielstand liegt unter Windows in `%APPDATA%\Godot\app_userdata\Inkora\saves\default.json` (lesbares JSON). „Neues Spiel“ im Pausenmenü legt den alten Stand daneben (`default.json.old-…`), gelöscht wird nichts.

## Tests
```bash
godot --headless --path . --script res://tests/run_tests.gd
```
Der Runner führt alle `tests/test_*.gd` aus (Methoden `test_*`, Basis `TestCase`). Exit-Code 0 heißt alles grün; Skriptfehler im Log zählen als Fehler.

## Addons
Spiel-Addons liegen in `packs/`. Das Basisspiel ist selbst ein Addon: `packs/inkora/`.

## Schriften
Caveat und Patrick Hand liegen in `client/ui/fonts/`, beide unter der SIL Open Font License 1.1 (Lizenztexte daneben). Quelle: github.com/google/fonts.
