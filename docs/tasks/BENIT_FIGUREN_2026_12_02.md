# Benit-Vorkommen und Figurenvergleich (02.12.2026)

## Ziel und Ursache
Vier bestätigte Low-Poly-Kristallfelsen in Grün, Rot und Blau als bestückbare Benit-Vorkommen im Editor anbieten. Zwei getrennte Figurenvergleiche (größerer Kopf und Gesamthöhe wie Kenney) vorbereiten; Einsatzfigur nicht ersetzen.

## Umfang / Nicht-Ziele
Editorpalette, existierende E2-Vorkommen und Szenario-Resource-Sites; keine neue Ressourcenwahrheit, keine Spielstands-IDs umbenennen. Keine Freigabe der Figuren oder dauerhafte Umstellung ihres Maßstabs.

## Verträge
`docs/dev/map_editor_asset_workflow_contract.md`, `docs/dev/graphics_reference_revision_contract.md`, `docs/dev/location_resource_interaction_contract.md`.

## Akzeptanz
12 wählbare Kombinationen, passend farbig und 500–1000 Dreiecke; zugeordnete Ressourcenart bleibt beim Setzen, Speichern und Laden erhalten, Menge einstellbar. Alte E2-Vorkommen bleiben kompatibel. Maßstabs- und Figurenvarianten sichtbar vergleichen. Visuelle Kandidaten und Einschränkungen kennzeichnen.

## Betroffene Dateien
Editor-Katalog und Asset-Mapping, E2-Bestückung, Props-Schema, lokale Grafikdateien und gezielte Prüfungen.

## Lokale Prüfung
Godot-Import, E2-Verifier und gezielter Verifier für Palette, Farben, Anker und Speichern; native Bildprüfung. Figurenkandidaten auf Armatur und sichtbare Posen prüfen.

## Risiken / offen
A/B/C zu Grün/Rot/Blau als vorläufige Zuordnung; Materialfarbwechsel darf Geometrie nicht überfärben. Ausgangslage ist aktueller Main 0d9212b46 (Integration-Branch ist deutlich älter); keine Main-Arbeit. Große Kopfänderung benötigt Skelett- und Animationsprüfung vor Einsatz.

## Ergebnis 02.12.2026
- Vier Formen je Grün/A, Rot/B und Blau/C, je 604/764/862/972 Dreiecke, 512×512-Textur. Source und Referenz liegen unter `art/benit_20261202/source`; der Export ist ein separater Kandidat.
- Zwölf Editor-Paletteneinträge in `auftrag`: Farbe und alte Item-ID sind gekoppelt, Menge ist einstellbar. E2-Szenarioanker übernimmt die Darstellungs-ID, Drehung und Größe. Im Einsatz vor Entdeckung unsichtbar; der vorhandene Ortsressourcenpfad erstellt nach Entdeckung das zugehörige Modell. Älteres `e2_vorkommen` bleibt unverändert.
- Godot 4.6.2: Import ohne Fehlerzeile; `benit_editor_20261202_verifier` PASS 12 Varianten inkl. Palette, Art, Menge, Sync, Speichern/Laden, Transformation; `benit_runtime_20261202_verifier` PASS 12; bestehender `editor_e2_bestuecken_verifier` PASS 84/0. Visualprüfung der zwölf Modelle in isolierter Godot-Szene; vollständiger manueller Editor-/Abbau-Durchlauf offen.
- Einschränkung Bestand: `LocationResourceRuntime.configure()` übernimmt zusätzliche Editor-Sites nur, wenn der Ort keine eigenen Ressourcenbestände hat; bei bestehenden Kampagnenorten nicht als funktionsfähig behaupten.
- Figur: Größenvergleich als Godot-Sichtprobe: bestehende neue Figur, größerer Kopf als Skeleton-Pose und neu skaliert auf Kenney-Größe. Keine neue Modell-/Rig-Datei oder produktive Figurenumstellung; Animationen und Kopfanschlüsse nicht abgenommen.
