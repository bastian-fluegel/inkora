# ADR-002: GDScript als Sprache

Status: akzeptiert
Datum: 2026-11-27

## Kontext
Pale Ink wird in Godot 4 gebaut (Kandidat aus der Stack-Diskussion). Zur Wahl stehen GDScript und C#.

**Qualitäten (priorisiert)**
1. Tempo beim Bauen für einen Einzelentwickler mit KI-Unterstützung
2. Erweiterbarkeit durch Addons, die zur Laufzeit geladen werden
3. Plattformen: PC zuerst, Mobile und Web offen halten

**Constraints:** Bastian kennt Python, arbeitet unter Windows 11, viel mit Claude Code und Cursor.

## Optionen
**A) GDScript (gewählt)**
- \+ nah an Python, flache Lernkurve
- \+ tief in Godot integriert, die meisten Beispiele in der Doku
- \+ zur Laufzeit nachladbar, passt zu Addons
- \+ Export auf alle Godot-Plattformen inklusive Web
- − langsamer als C# bei schwerer Rechenlast
- − kleineres Ökosystem außerhalb von Godot

**B) C#**
- \+ schneller, großes .NET-Ökosystem, starke Typisierung
- − in Godot 4 kein Web-Export für C#-Projekte
- − neue Sprache für Bastian, mehr Einrichtung
- − Addons in C# laden ist aufwendiger

**C) Java (Vergleich mit Minecraft)**
- − keine fertige Engine; Grafik, Physik, Editor und Export müssten zusammengebaut werden
- Minecraft nutzte Java, weil Notch es kannte. Dieselbe Begründung zeigt bei Bastian auf GDScript.

## Entscheidung
Wir wählen **GDScript**, weil es am schnellsten ins Bauen führt, Addons zur Laufzeit erlaubt und alle Plattformen offen hält.

## Konsequenzen
- Export ergibt eine normale ausführbare Datei; GDScript liegt im Paket (optional als Binary Tokens).
- Exportierter Code lässt sich zurückübersetzen → keine Geheimnisse im Client.
- Wird ein Teil später zu langsam (z. B. Weltgenerierung), wird genau dieser Teil als GDExtension (C++ oder Rust) nachgerüstet.
- Neu prüfen: wenn Profiling zeigt, dass GDScript ein Engpass ist.
