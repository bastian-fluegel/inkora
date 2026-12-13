# ADR-018: Automatische Erinnerung statt Notieren

Status: akzeptiert für den PWA-Prototyp; Übernahme ins Godot-Spiel offen
Datum: 2026-12-13

## Kontext
Beim Testen des PWA-Prototyps hat Bastian das bewusste Notieren als störend empfunden: Es unterbricht nach jeder Entscheidung und lenkt ab. Gewünscht ist eine automatische Erinnerung. Gleichzeitig soll der Spiegel am Ende Wirkung behalten (ADR-015).

## Entscheidung
- Die Figur merkt sich Ereignisse **von selbst**. Es gibt kein Notieren mehr.
- Nach Entscheidungen merkt sie sich die **freundlichere Fassung** („Ich hatte selbst nicht genug.“), nicht die Tatsache („… Ich trug drei Äpfel bei mir.“). Die Tatsache steht nur in der Chronik.
- Erinnerungen **verblassen** über Nacht und werden dann **vage** („Jemand im Dorf wollte etwas von mir.“). Bitten und Versprechen verschwinden schließlich aus „Woran du denkst“.
- Wiedersehen der beteiligten Person oder Rückkehr an den Ort holt eine Erinnerung zurück („Dir fällt wieder ein: …“).
- Der Spiegel zeigt links, **woran du dich erinnerst** (so verblasst, wie es ist), rechts die Chronik.

## Abwägung
- (+) Kein Unterbrechen, das Spiel bleibt im Fluss.
- (+) Die Säule „Selbstbild“ bleibt erhalten, sie entsteht jetzt aus der Natur der Erinnerung statt aus einer Wahl des Spielers. Das Vergessen trifft Menschen und Taten, wie im Leitstern gefordert.
- (−) Der Spieler formuliert nichts mehr selbst. Ein Teil der Selbstprüfung („Wie schreibe ich das auf?“) fällt weg.
- (−) Weicht von M2 (Aktion `note`) ab.

## Konsequenzen
- Für Godot muss entschieden werden, ob M2 und die Säule „Tagebuch = Selbstbild“ angepasst werden. Bis dahin gilt im Godot-Projekt weiter ADR-015/ADR-008.
