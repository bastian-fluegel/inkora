# ADR-019: Fallhöhe ohne Gewalt und ein inszenierter Spiegel

Status: akzeptiert für den PWA-Prototyp; Vorlage für M7/M8 in Godot
Datum: 2026-12-13

## Kontext
Rückmeldung von Bastian nach dem ersten vollständigen Durchlauf: „geht in die richtige Richtung, flasht aber noch nicht“. Ursachen: Es konnte nichts verloren gehen, die Figuren waren nur Bittsteller, der Spiegel war eine Liste, das Vergessen war in der Welt nicht spürbar.

## Entscheidung
1. **Schicksale statt Punkte:** Am Morgen von Tag 5 werden aus den Entscheidungen Schicksale gebildet (Mara: wohlauf / schwach / fort; Ena: wohlauf / bettlägerig; Lio erkrankt, wenn der Fremde im Dorf schlief). Sie zeigen sich in der Welt (leere Hütte, Tuch auf der Schwelle, hörbarer Husten), nie als Wertung. Es gibt keinen Moralwert; die Stärke ist eine interne Rechnung aus Gütern und Hilfe.
2. **Knappheit:** weniger Äpfel und Äste, steigender Holzbedarf, Zusammenbruch bei Hunger oder Durst. Heilkraut reicht nicht für alle, die es brauchen.
3. **Bindung vor der Bitte:** Jede Hauptfigur stellt sich erst vor (Lio läuft am ersten Tag hinterher, Mara erzählt von ihrem Sohn, Tomas zeigt seine kranke Tochter), bevor sie um etwas bittet.
4. **Vergessen in der Welt:** Wer nicht getroffen oder drei Nächte nicht gesehen wurde, hat für den Spieler keinen Namen („die alte Frau“).
5. **Spiegel als Szene:** Zeile für Zeile, links die Erinnerung (so verblasst, wie sie ist), rechts die Tatsache. Danach „Im Schnee“: was aus den Menschen wurde, in beschreibenden Sätzen. Ruhige Töne, schwarzer Grund, kein Kommentar.

## Konsequenzen
- Erinnerungen sind über `ref` an die Tatsache gekoppelt, aus der sie entstanden.
- Die Verlust-Bilder bleiben uneindeutig (Mara ist „fort“), damit das Spiel nicht urteilt und nicht drastisch wird.
- Prüfen beim Spielen: Ist die Knappheit zu hart? Im Zufallstest ist Mara in etwa der Hälfte der Läufe fort.
