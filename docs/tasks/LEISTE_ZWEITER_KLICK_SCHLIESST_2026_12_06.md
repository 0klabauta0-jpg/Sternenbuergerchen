# Leiste: zweiter Klick schließt (06.12.2026)

## Ziel / Problem
Playtest: „wenn ich wieder auf Smart Mobile klicke, dann soll diese Smart Mobile Seite zugehen, genauso wie bei Bauen, Werkstatt und so weiter.“

## Stand nach Zusammenführung
Das Umschalten der Fenster kommt aus `RRR_WERKSTATT_BILDER_2026_12_06` (`_on_rail_entry` → `UiShellDrawer.close`). Dieser Task ergänzt nur die Sternkarte: Sie ist eine eigene Ansicht und kein Fenster, ein zweiter Klick führt ebenfalls zurück zur Basis. Der Zustandsbesitz bleibt unverändert (Modus beim Presenter, Fenster beim Drawer).

## Nicht-Ziele
Basis, Einsatz und Laden schalten nicht um. Die Hinweisziele Trupp und Lager wechseln nur die Spalte.

## Akzeptanz / Prüfung
- `rail_second_click_closes_verifier` 17/0: Smart Mobile, Bauen, Werkstatt, Leute & Material, Flugdeck, RRR-Service und Sternkarte öffnen und schließen, Bauen→Werkstatt wechselt, Lager bleibt offen. Mit der Werkstatt-Lösung allein 16/1 (Sternkarte).
- `homebase_rail_toggle_verifier` 62/0.

## Risiken
Keine bekannten.
