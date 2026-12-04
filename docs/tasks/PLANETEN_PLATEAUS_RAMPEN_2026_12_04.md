# Plateaufelsen und Klippenwege auf den aktiven Bodenkarten

Die dunklen, eigenständigen Plateaufelsen folgen auf allen aktiven Bodenkarten derselben Maßidee. Ihre Platzierung darf sich für freie Lauf- und Landewege verschieben. Die hellen Geländeklippen erhalten an ausgewählten Stellen begehbare Rampen und Zwischenstufen. Kestrel und Windbruch hatten im Einsatzgebiet keine eigenständigen Tafelberg-Modelle. Für beide kommt ein platzierter Tafelberg in ein vermessenes freies Areal. Die anderen Karten werden nach ihren eigenen Gelände- und Modellquellen bearbeitet.

Der Vertrag bleibt `docs/dev/terrain_truth_visual_audit_contract.md`. Diese Revision betrifft die Bodenkarte und ihre Requisiten. Einsatzmarker, Aufbauten, Landedecks und Hexmaß bilden den unveränderten Bezug. Kein separater Renderingpfad entscheidet über Bewegung oder Sicht. Die neuen Felskörper besitzen dafür belegte Hexe. Die neuen Rampen verwenden die expliziten Höhenkanten. Frühere aktive Spielstände werden über die exakten Registry-Fingerprints aufgelöst.

Für Kestrel und Windbruch liegen die Reproduktion in `scripts/tools/place_regional_plateau_paths.py`, die Karten in `maps/` und die Rückwärtsdeltas in `data/reference/field_scale_legacy/`. Abnahme über Landedeck-, Standort-, Gelände- und Historienprüfer sowie beidseitige Wegprüfung der Rampen. Der Sichtabgleich im normalen Zoom bleibt Teil der Fensterprüfung.
