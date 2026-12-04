# Requisiten und westlicher Seecontainer in GM01

## Ziel und Referenz

Die native Nutzeraufnahme zeigt vier stilfremde Objekte am Einsatzziel. Displaytisch, Computer mit Sockel, Bank und Palette werden aus dem regulären Feldlayout entfernt. Der Seecontainer am Westlandedeck wird ausgehend von seiner bisherigen Spielgröße gleichmäßig verdoppelt.

Referenz ist die Nutzeraufnahme codex-clipboard-30d6ff68-9247-4820-84bd-532987d6afc8.png aus dem GM01-Windows-Lauf (SHA-256 177ef58fbe5049fc2778bbc03f587fd0392e9e878acf86b251bd3df962fbbe1). Maßstab und Bodenbindung folgen STILGUIDE.md sowie docs/dev/graphics_reference_revision_contract.md und docs/dev/gm01_frontier_map_contract.md.

## Abnahme

In der aktiven GM01-Ansicht fehlen alle vier Platzierungen. Die Karte gibt deren bisherige blockierte Felder frei, soweit sie von keiner sonstigen Geometrie benötigt werden. Der vergrößerte Seecontainer ist in drei Achsen doppelt so groß und erhält eine passende Bodenbelegung. Landedeck und regulärer Weg zum Ziel bleiben erreichbar. Verifier field_standard_pads_verifier und gm01_frontier_map_edge_verifier sowie native GM01-Bildprüfung.
