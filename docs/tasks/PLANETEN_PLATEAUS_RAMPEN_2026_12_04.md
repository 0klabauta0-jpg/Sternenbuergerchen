# Plateaufelsen und Klippenwege auf den aktiven Bodenkarten

Die dunklen, eigenständigen Plateaufelsen folgen auf allen aktiven Bodenkarten derselben Maßidee. Ihre Platzierung darf sich für freie Lauf- und Landewege verschieben. Die hellen Geländeklippen erhalten an ausgewählten Stellen begehbare Rampen und Zwischenstufen. Kestrel und Windbruch erhalten je einen neuen Tafelberg auf einer vermessenen freien Fläche. Die anderen Karten werden nach ihren eigenen Gelände- und Modellquellen bearbeitet.

Der Vertrag bleibt `docs/dev/terrain_truth_visual_audit_contract.md`. Diese Revision betrifft die Bodenkarte und ihre Requisiten. Einsatzmarker, Aufbauten, Landedecks und Hexmaß bilden den unveränderten Bezug. Kein separater Renderingpfad entscheidet über Bewegung oder Sicht. Die neuen Felskörper besitzen dafür belegte Hexe. Die neuen Rampen verwenden die expliziten Höhenkanten. Frühere aktive Spielstände werden über die exakten Registry-Fingerprints aufgelöst.

Für Kestrel und Windbruch liegen die Reproduktion in `scripts/tools/place_regional_plateau_paths.py`, die Karten in `maps/` und die Rückwärtsdeltas in `data/reference/field_scale_legacy/`. Abnahme über Landedeck-, Standort-, Gelände- und Historienprüfer sowie beidseitige Wegprüfung der Rampen. Der Sichtabgleich im normalen Zoom bleibt Teil der Fensterprüfung.

| Karte | Freie Flächen und neue Klippenwege |
| --- | --- |
| Kestrel | Tafelberg auf der südlichen Anhöhe. Zwei zweispurige Verbindungen an der hellen Klippe, mit zwei und vier Stufen. |
| Windbruch | Tafelberg auf der ebenen Fläche westlich des Landefelds. Je zwei Rampenstufen an zwei hellen Hängen. |
| [GM02 / Relaisgrat](GM02_TAFELBERGE_TERRASSEN_2026_12_04.md) | Zwei freistehende Tafelberge und zwei neue gestufte Zugänge am Relaisgrat. |
| [GM01](GM01_TAFELBERGE_TERRASSEN_2026_12_04.md) | Sechs dreifache Tafelberggruppen und drei neue Rampen auf der hellen Frachtterrasse. |
| [Aschental](ASCHENTAL_PLATEAUS_RAMPEN_2026_12_04.md) | Zwei isolierte Plateaufelsen und zwei Klippenanstiege mit gemeinsamer Mesh- und Hexgeometrie. |


Die Eingabekarten für das regionale Autorenskript stammen aus `2c65a79bd`. Kestrel und Windbruch bestanden die Prüfung aller neuen Rampenkanten in beide Richtungen mit aktiver Gebäude- und Zugangsbelegung. In beiden Fällen wurden auch die früheren Checkpoint-Fingerprints exakt wiederhergestellt.
