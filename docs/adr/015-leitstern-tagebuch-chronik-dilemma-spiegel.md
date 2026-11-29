# ADR-015: Leitstern – Tagebuch, Chronik, Dilemma, Spiegel

Status: akzeptiert
Datum: 2026-11-29

## Kontext
M3 bis M6 haben dem Tal Breite gegeben: Stil, Oberfläche, Wind, Tiere, Wasser, Geräusche. Das macht Inkora schöner, aber nicht unverwechselbar. Bastian hat den roten Faden festgehalten:

- **Ethisch-philosophische Dilemmata**, bei denen das Spiel nicht wertet, sondern nur die Konsequenzen liefert.
- **Am Ende hält das Spiel dem Spieler den Spiegel vor.**

Ohne diesen Kern wird die API ein aufgeblähtes, leeres Gerüst. Offen war außerdem: Ersetzen Dilemmata die Tagebuch-Mechanik aus ADR-007/008, oder gehören beide zusammen?

**Qualitäten (priorisiert)**
1. Das Spiel urteilt nie: kein Lob, kein Tadel, kein verborgener Moralwert
2. Die Wahrheit ist nachvollziehbar: Was geschah, steht unveränderlich im Server
3. Der Spieler ist frei, auch zur Selbsttäuschung
4. Später als Addon erweiterbar (Dilemmata und Figuren aus Packs)

## Optionen
**A) Tagebuch und Vergessen durch Dilemmata ersetzen**
- \+ einfacher
- − der Spiegel hat nichts, dem er die Taten gegenüberstellen kann; er wird zur Punkteliste

**B) Beide verbinden (gewählt)**
- \+ die Lücke zwischen Aufgeschriebenem und Geschehenem trägt das ganze Spiel
- \+ nutzt, was in M2 schon gebaut ist
- − mehr zu entwerfen, besonders Figuren und Folgen

**C) Dilemmata als lose Aufgaben ohne Bezug zum Tagebuch**
- \+ schnell umsetzbar
- − beliebig; die Themen Erinnerung und Wahrheit laufen ins Leere

## Entscheidung
Inkora steht auf vier Säulen:

| Säule | Wer | Bedeutung |
|---|---|---|
| **Tagebuch** | Spieler | Selbstbild: was er festhalten wollte. Er wählt, was er notiert, darf weglassen, Tinte verblasst (ADR-007/008). |
| **Chronik** | Server | Wahrheit: was wirklich geschah. Pro Spieler, unsichtbar während des Spiels, unveränderlich. |
| **Dilemma** | Packs/Welt | Brücke: Situationen, in denen eigenes Überleben und das anderer kollidieren. Keine richtige Antwort, jede Wahl kostet etwas. |
| **Spiegel** | Spiel | Ende eines Zyklus: Tagebuch und Chronik nebeneinander, ohne Kommentar. Danach geht es im freien Modus weiter. |

**Das Vergessen verschiebt sein Gewicht** von Dingen zu Menschen und Taten: Versprechen, Schulden, Begegnungen, was jemand erzählt hat. Nicht Notiertes verblasst in der Erinnerung des Spielers; Figuren erinnern sich trotzdem, auf ihre eigene Weise. Die Apfel-Drift bleibt als kleines Zeichen, dass die Welt sich verändert.

**Verbindliche Regeln**
1. **Spieltexte werten nie.** Kein „gut gemacht“, kein „das war grausam“, auch nicht versteckt in Tonfall oder Belohnung.
2. **Kein Moralwert.** Die Chronik speichert Tatsachen (wer, was, wann, wo, wem), keine Bewertung. Nichts wird zu „gut/böse“ zusammengerechnet.
3. **Folgen zeigen sich in der Welt**, nicht als Meldung: Zustand und Verhalten von Figuren, Dinge, Orte, Gespräche.
4. **Folgen dürfen verzögert sein.** Was heute geschieht, kann sich erst Tage später zeigen.
5. **Der Spiegel zeigt, er urteilt nicht.** Keine Zahlen, keine Etiketten, keine Zusammenfassung der „Persönlichkeit“.
6. **Figuren dürfen sich anders erinnern** als die Chronik. Die Chronik bleibt die Wahrheit; das Tagebuch bleibt unverändert (die Oberfläche lügt nie).
7. **Die Chronik erreicht den Client erst im Spiegel.** Während des Spiels sieht der Spieler sie nicht und kann nicht „spicken“.

**Datenmodell (Skizze)**
```
ChronicleEntry
  id: int
  game_hours: float
  kind: StringName        # aus dem Pack, z. B. inkora:shared_food
  player_id: int
  others: Array[String]   # beteiligte Figuren-IDs
  place: String           # optional, Ortsname aus dem Pack
  details: Dictionary     # Tatsachen, keine Bewertung
```
Gespeichert pro Spieler im Spielstand (ADR-010), nur angehängt, nie geändert.

## Sicherheit (kurz)
| Bedrohung | Szenario | Gegenmaßnahme |
|---|---|---|
| Information Disclosure | Spieler liest die Chronik vorzeitig und spielt „auf den Spiegel hin“ | Chronik bleibt im Server, nicht im Snapshot (Regel 7) |
| Tampering | Spieler ändert die Chronik im Spielstand | Im Einzelspieler akzeptiert (eigene Erfahrung); im Mehrspieler nur serverseitig |
| Repudiation | Unklar, warum eine Folge eintrat | Chronik-Eintrag mit Ursache in `details`, für Tests und Fehlersuche |

## Konsequenzen
- **Feature-Stopp für Breite:** keine neuen Tiere, Pflanzen oder Effekte, bis M7 und M8 stehen.
- **Prüffrage für jeden Meilenstein:** „Dient das einem Dilemma, seinen Folgen oder dem Spiegel?“ Wenn nicht, wartet es.
- **M7 „Das erste Dilemma“** und **M8 „Der Spiegel“** kommen vor „Müde und kalt“ (Energie, Schlaf, Wärme).
- Die Story-API für Packs (Figuren, Dilemmata, Chronik-Arten) entsteht **erst nach M7/M8**, genau so groß, wie diese beiden sie gebraucht haben.
- Offen, je mit eigenem ADR: wann ein Zyklus endet (z. B. erster Frühling), wie Figuren und Gespräche ohne Wertung funktionieren, wie Figuren sich „anders“ erinnern.
- Neu prüfen: wenn Spieltests zeigen, dass der Spiegel als Urteil empfunden wird.
