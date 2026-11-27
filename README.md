# Inkora

Ein gewaltfreies Überlebensspiel im Skizzenbuch-Stil (Arbeitstitel). Godot 4 + GDScript.

- Vision: [docs/VISION.md](docs/VISION.md)
- Entscheidungen: [docs/adr/](docs/adr/)
- Regeln für die Arbeit mit Claude Code: [CLAUDE.md](CLAUDE.md)

## Starten
1. Godot 4 (Standardversion, nicht .NET) von godotengine.org installieren.
2. In Godot „Importieren“ bzw. „Neues Projekt“ in diesem Ordner anlegen.
3. Mit F5 startet das Tal (`client/view/valley.tscn`).
4. Meilenstein M1 steht in `CLAUDE.md`.

## Steuerung
| Aktion | Tastatur/Maus | Gamepad |
|---|---|---|
| Laufen | W A S D | linker Stick |
| Umschauen | Maus oder Pfeiltasten | rechter Stick |
| Springen | Leertaste | A |
| Rennen | Umschalt | linken Stick drücken |
| Maus freigeben / einfangen | Esc / Linksklick | – |

## Tests
```bash
godot --headless --path . --script res://tests/test_valley_terrain.gd
```

## Addons
Spiel-Addons liegen in `packs/`. Das Basisspiel ist selbst ein Addon: `packs/inkora/`.
