# ADR-003: Renderer „Compatibility“

Status: akzeptiert
Datum: 2026-11-27

## Kontext
Godot 4 bietet drei Renderer: Forward+, Mobile und Compatibility (OpenGL 3.3 / OpenGL ES 3.0 / WebGL 2). Der Aquarell-Look entsteht im Shader (Pigmentflecken, Tusche-Konturen, Nebel ins Papier). Der Renderer bestimmt, welche Werkzeuge der Shader dafür hat. Ein späterer Wechsel kostet viel, weil Shader und Licht daran hängen.

**Qualitäten (priorisiert)**
1. Läuft auch auf schwächeren Laptops und älterer Grafik
2. Plattformen offen halten: Web und Mobile später möglich
3. Genug Werkzeug für den Skizzenbuch-Stil

## Optionen
**A) Compatibility (gewählt)**
- \+ läuft auf der breitesten Hardware, auch ohne Vulkan/D3D12
- \+ einziger Renderer mit Web-Export
- \+ derselbe Renderer auf PC und Mobile, keine zwei Shader-Welten
- \+ der Stil ist bewusst schlicht, „Lesbarkeit vor Kunst“
- − kein SDFGI, kein volumetrischer Nebel, kein SSAO/SSR
- − weniger Lichter pro Objekt, einfachere Schatten
- − Tiefen- und Bildschirm-Texturen im Shader eingeschränkter als bei Forward+

**B) Forward+**
- \+ alle Effekte, volumetrischer Nebel, Tiefenpuffer für Konturen einfach
- − braucht Vulkan, D3D12 oder Metal; schwache Hardware fällt raus
- − kein Web-Export

**C) Mobile**
- \+ moderner als Compatibility, für Mobilgeräte gedacht
- − braucht ebenfalls Vulkan/D3D12/Metal, kein Web
- − kein klarer Vorteil gegenüber A für diesen Stil

## Entscheidung
Wir wählen **Compatibility**, weil Inkora auf möglichst vielen Rechnern laufen soll und der Stil ohnehin auf Lesbarkeit statt auf schwere Effekte setzt.

## Konsequenzen
- Nebel ist Tiefennebel aus dem `Environment` oder selbst im Shader gebaut, kein volumetrischer Nebel.
- Tusche-Konturen entstehen ohne Bildschirm-Nachbearbeitung, z. B. über eine zweite, nach außen geschobene Hülle (inverted hull) oder Kanten im Material.
- Aquarellflecken und Papierstruktur kommen aus Texturen und Rauschen im Material-Shader.
- Neu prüfen: wenn ein zentraler Stil-Baustein nachweislich nur mit Forward+ geht.
