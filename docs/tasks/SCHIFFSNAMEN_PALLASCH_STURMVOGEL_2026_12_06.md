# Schiffsnamen: Pallasch (Cutlass) und Sturmvogel (Buccaneer) (06.12.2026)

## Ziel / Problem
Nutzerwahl (über den Dirigenten weitergegeben): „Pallasch gefällt mir gut.“ und „Sturmvogel ist auch ein netter Begriff für die Buccaneer.“ Alle Anzeigetexte heißen jetzt „Pallasch“ (statt des Zwischennamens „Entermesser“) und „Sturmvogel“ (statt „Buccaneer“). Beide sind maskulin: der Pallasch, des Pallaschs, einen feindlichen Pallasch; der Sturmvogel, des Sturmvogels, einen feindlichen Sturmvogel, Mehrzahl Sturmvögel.

## Umfang
- Anzeigetexte in `data/` (Aufträge, Briefings, Hinweise, Handel, Gefecht-Starts, Schiffskatalog, Ausrüstung), Zeichenketten in `scripts/` (Raumbegegnung, Tutorial, Ablehnungsgründe, Startkonfiguration, Punktebudget, Intro, Schiffstitel) und `docs/handbook/handbuch.html`. Grammatik von Neutrum („das Entermesser“) und Femininum („die Buccaneer“) auf Maskulinum umgestellt.
- Funk: `AIR_HOSTILE_DISPLAY_NAMES` kennt jetzt auch `buccaneer` → „Sturmvogel“. Vorher erzeugte `capitalize()` den Text „Piraten-Buccaneer abgeschossen.“
- Kennungen, Dateinamen und Spielstandfelder bleiben `cutlass…`/`buccaneer…`. Der Dateiname `entermesser_anzeigename_verifier.gd` bleibt zur Nachverfolgbarkeit, sein Inhalt prüft den Pallasch.

## Nicht-Ziele
Keine Migration alter Spielstände (gespeicherte `display_name` wie „Buccaneer“ oder „Cutlass“ bleiben, alte Stände verfallen). Datierte Fremdreferenzen in `data/reference` und Kommentare bleiben.

## Akzeptanz / Prüfung
- `entermesser_anzeigename_verifier` (auf Pallasch umgestellt, maskuline Grammatik, früherer Name verboten) 12/0.
- `sturmvogel_anzeigename_verifier` (neu, analog) 12/0.
- Prüfer mit Anzeigetexten nachgezogen (Pallasch/Sturmvogel in Erwartungswerten); Ergebnisse in `docs/IMPLEMENTATION_STATUS.md`.

## Risiken / offen
- Bildreferenzen und ältere Task-/Review-Dokumente nennen noch die alten Namen (Historie, nicht angezeigt).
- Playtest in der exe steht aus.
