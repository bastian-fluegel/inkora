# ADR-009: Pflanzen und Streuregeln

Status: akzeptiert
Datum: 2026-11-28

## Kontext
M3 verlangt Pflanzen (Bäume, Büsche) über die API aus `packs/inkora`, mit einfacher Kollision. Viele Bäume einzeln in JSON zu platzieren ist mühsam. CLAUDE.md nennt „Weltgenerierung durch Addons“ unter „Nicht jetzt“. Bastian hat entschieden: Pflanzen werden **nach Regeln verteilt**.

**Qualitäten (priorisiert)**
1. Inhalt im Pack, Mechanik im Kern (Regel 3)
2. Wiederholbar: gleicher Seed, gleiche Bäume (Server = Wahrheit, später Speichern und Mehrspieler)
3. Läuft flüssig auf schwacher Hardware (ADR-003)

## Optionen
**A) Streuregeln aus dem Pack, verteilt vom Kern (gewählt)**
- \+ wenige Zeilen JSON für ein ganzes Wäldchen
- \+ der Kern behält die Kontrolle: Gelände, Grenzen, freie Flächen
- − die Verteilung ist eine Annäherung, keine Handarbeit

**B) Jede Pflanze einzeln platziert**
- \+ volle Kontrolle
- − hunderte Einträge, schwer zu pflegen

## Abgrenzung
Das ist **keine** Weltgenerierung im Sinne von „Nicht jetzt“: Gelände, Talform und Biome bleiben im Kern und kommen nicht aus Packs. Packs bestimmen nur, **was** wächst und **wie dicht**; **wo genau**, entscheidet der Kern nach seinen Regeln.

## Entscheidung
**Pflanzen** (`data/plants.json`):

| Feld | Bedeutung |
|---|---|
| `id`, `name` | wie üblich |
| `visual` | Grafik im eigenen Pack (wie bei Gegenständen) |
| `collision_radius` | Stamm-Radius in Metern, 0–3; 0 = man geht hindurch (z. B. Büsche) |

**Streuregeln** (`data/scatter.json`):

| Feld | Bedeutung | Standard |
|---|---|---|
| `id`, `plant` | Regel-ID und Pflanzen-ID | – |
| `count` | wie viele, 1–2000 | – |
| `slope_min`, `slope_max` | erlaubte Steilheit (1 = 45°) | 0 / 0,6 |
| `height_min`, `height_max` | erlaubte Geländehöhe in Metern | ohne Grenze |
| `spacing` | Mindestabstand zu Pflanzen derselben Regel in Metern, 0,5–20 (siehe Nachtrag) | 3 |
| `scale_min`, `scale_max` | Größenschwankung, 0,5–2 | 0,85 / 1,15 |

**Verteilung im Kern** (`PlantScatter`): Zufall aus Seed und Regel-ID, also wiederholbar. Pro Pflanze bis zu 30 Versuche; ein Ort gilt, wenn er im Tal liegt, Steilheit und Höhe passen, der Mindestabstand eingehalten ist und er frei bleibt. **Frei bleiben** der Startplatz (6 m) und die Ursprungsorte aller Platzierungen (2,5 m). Was keinen Platz findet, entfällt; insgesamt höchstens 5000 Pflanzen (bis M6: 3000).

**Kollision:** Pflanzen mit `collision_radius` > 0 sind Kreise auf dem Boden. `PlayerMotion` schiebt die Figur aus ihnen heraus (Figur-Radius 0,35 m) und nimmt den Geschwindigkeitsanteil in den Stamm weg. Ein Raster (`ObstacleGrid`, 8-m-Zellen) hält die Suche schnell. Wandernde Äpfel landen nicht in Stämmen.

**Übertragung und Darstellung:** Pflanzen ändern sich vorerst nicht; der Client bekommt sie einmal in der Begrüßung. Er zeichnet sie mit **MultiMesh**: Aus der Grafik-Szene einer Pflanze wird jedes Mesh-Teil (samt Material, Lage und Schattenwurf) zu einem MultiMesh. So bleibt die Grafik eine austauschbare Szene (Regel 9), gezeichnet wird sie aber mit wenigen Aufrufen.

## Nachtrag (2026-11-29, M6)
Mit Gräsern und Blumen fanden Stämme und Felsen keinen Platz mehr, weil `spacing` gegen **alle** Pflanzen galt. Neu: `spacing` gilt zwischen Pflanzen derselben Regel. Feste Pflanzen (`collision_radius` > 0) halten zusätzlich 0,4 m Luft zu allem, was danach kommt, und nichts wächst in ihnen. Für Gräser und Blumen steigt die Obergrenze auf 5000 Pflanzen.

## Konsequenzen
- Pflanzen sind Weltzustand im Server. Fällen, Wachsen oder Jahreszeiten sind offen; dann müssten Änderungen auch in die Snapshots.
- Pflanzen verdecken für die Drift-Sicht nichts (die Regel bleibt vorsichtig).
- Neu prüfen: wenn Packs Pflanzen an bestimmte Orte binden wollen (z. B. „Weide am Bach“) oder Biome kommen.
