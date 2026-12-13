# ADR-016: Retro-Look aus Würfeln, schräge Kamera, Tippen zum Laufen

Status: akzeptiert
Datum: 2026-12-13
Ersetzt: den Aquarell-Stil aus M3 (Stil-Shader, `watercolor_strength`); ADR-003 (Renderer Compatibility) gilt weiter.

## Kontext
Bastian hatte das Gefühl, sich mit Inkora übernommen zu haben. Der Aquarell-Stil in First-Person war aufwendig, schwer zu zeichnen und lenkte vom Kern ab. Gewünscht ist „total Retro“, eine Mischung aus Super Mario, Pokémon und Minecraft, in der die Dilemmata im Zentrum stehen. Über mehrere Look-Tests (`docs/look/retro-test.html`, Three.js) wurde die Richtung festgelegt: kantig wie Würfel, Anmutung wie das alte *Age of Empires*.

**Qualitäten (priorisiert)**
1. Lesbar und handytauglich: Figuren, Gegenstände und Texte sind klar erkennbar, Steuerung per Tippen
2. Einfach herzustellen: Inhalte aus Würfeln statt gezeichneter Aquarelle
3. Läuft auf schwacher Hardware (ADR-003, MacBook mit Boot Camp, Handys)

## Optionen
**A) Aquarell in First-Person behalten** – stimmungsvoll, aber teuer und schwer zu füllen
**B) 2D-Pixelgrafik von oben (Pokémon)** – billig, aber kompletter Neubau der Welt in 2D
**C) Würfelwelt in 3D, schräg von oben, orthografisch (gewählt)** – Retro-Gefühl, nutzt Server, Weltmodell und Logik weiter; nur `client/view` und die Eingabe ändern sich

## Entscheidung
**Look (in den Tests festgelegt)**
| Baustein | Festlegung |
|---|---|
| Welt | Würfel: Gelände 0,5 m, Dinge (Bäume, Hütten, Felder, Äpfel) 0,25 m |
| Farben | volle Farben, erdige Töne (Oliv, Braun, Ocker, Stroh), keine Paletten-Reduktion |
| Auflösung | volle Auflösung (1 Pixel), kein Verpixeln, kein Dithering |
| Licht | eine Sonne mit Schatten, weiches Umgebungslicht, flache Flächen (kein Glätten) |
| Figuren | einfache Würfel-Figuren, etwa 1,1 m hoch |
| Oberfläche | Holz, Goldrand, Pergament für Dialoge (wie im Look-Test); Texte immer in voller Auflösung |

**Kamera**
- Orthografisch, **Neigung fest 30°**
- Drehen nur in **45°-Schritten** (Aktionen `rotate_left`, `rotate_right`), weich eingerastet
- **Zoom stufenlos** (Kneifen mit zwei Fingern, Mausrad, Tasten + und −), begrenzt
- **Karte verschieben** durch Ziehen; die Kamera folgt dann nicht mehr der Figur
- **Zentrieren** per Knopf (Aktion `center_camera`); die Kamera folgt wieder der Figur
- Kamera rastet auf das Pixelraster ein, damit Kanten nicht flimmern

**Steuerung**
- **Boden antippen** = hinlaufen. **Figur oder Gegenstand antippen** = hinlaufen und damit umgehen (aufheben, ansprechen).
- Tastatur und Gamepad bleiben (Regel 8), Bewegung relativ zur Kamera.
- **Server = Wahrheit (Regel 1):** Der Client schickt nur das **Ziel** (Ort oder Ziel-ID). Der Server sucht den Weg (A* auf dem Raster, 8 Richtungen, Stufen bis 2 Würfel) und bewegt die Figur. Der Client zeigt nur den Zielmarker.

## Konsequenzen
- Die Aquarell-Shader (`watercolor_*`, `ink_outline`) und `watercolor_strength` entfallen. Packs liefern Würfel-Grafiken (Szenen aus Würfeln oder MultiMesh-Daten), Regel 9 (austauschbare Darstellung) bleibt.
- Das Gelände wird ein Höhenraster in 0,5-m-Stufen; `PlayerMotion` bekommt Stufen statt Hängen. Kollision über das Raster (`blocked`).
- **Drift-Regel (ADR-008) muss angepasst werden:** „außer Sicht“ heißt jetzt außerhalb des Bildausschnitts der Kamera (Abstand um den Blickpunkt, abhängig von Zoom), nicht mehr ein Blickkegel der Figur.
- Verdeckung: Steht die Figur hinter Bäumen oder Dächern, werden diese durchsichtig oder die Figur bekommt einen Umriss (eigener Schritt).
- Die Oberfläche aus M5 (Tuschtal-Stil) wird auf Holz, Gold und Pergament umgestellt.
- Neu prüfen: wenn die Leistung auf Handys mit vielen Würfeln nicht reicht (dann Würfel zu Flächen zusammenfassen statt einzeln zeichnen).
