# ADR-022: Philosophie als Staffel, Lehre erst danach im Buch
Status: akzeptiert
Datum: 2026-12-13

## Kontext
Bastian möchte die großen Fragen und Dilemmata der Philosophie im Spiel abbilden, mit guter Abwechslung zwischen Lehre und Dilemma. Leitstern (ADR-015): Spieltexte werten nie, das Spiel stellt Fragen statt Antworten zu geben.

## Optionen
A) Lehre im Spiel: Figuren nennen Denker und Theorien beim Namen
 + Lernwirkung sofort
 − bricht die Spielwelt, wirkt belehrend, lenkt die Wahl
B) **Lehre danach:** Im Spiel wird erlebt, Namen und Positionen stehen erst im Buch „Mehr erfahren“
 + Wahl bleibt unbeeinflusst, Spiel zuerst, Philosophie als Aha danach
 − Wer das Buch nicht öffnet, lernt die Namen nie

## Entscheidung
Wir wählen **B** (Entscheidung Bastian). Rhythmus je Tal: Erleben → Begegnung (eine Figur lebt eine Haltung) → Dilemma → verzögerte Folgen → Buch.

Regeln für das Buch:
- öffnet sich erst, wenn der Zyklus vorbei ist; erreichbar im Pausenmenü und nach dem Spiegel
- jeder Eintrag: Frage, was im Tal geschah, **mindestens zwei Positionen**, eine Quelle zum Weiterlesen
- keine Bewertung, keine wörtlichen Zitate ohne geprüfte Quelle
- Einträge, die der Spieler erlebt hat, stehen oben („in deinem Tal“)

Umfang: kein Anspruch auf „die gesamte Philosophie“, sondern ein kuratierter Kanon (~30 Kernfragen) in Staffeln. Jede große Frage bekommt ein eigenes Tal (Pack). Erstes neues Tal: „Der Ring“ (Ring des Gyges), weil es Chronik gegen Selbstbild direkt spiegelt.

## Konsequenzen
- Pack-Format: neue Datei `book.json` (`files.book`), vom Validator geprüft (zwei Positionen Pflicht).
- Jeder Buchtext braucht Recherche; Inhalte vor Veröffentlichung gegenprüfen.
- Nächste Engine-Erweiterungen nur bei Bedarf eines Tals (z. B. zufällige Rollen für „Der Schleier“).
