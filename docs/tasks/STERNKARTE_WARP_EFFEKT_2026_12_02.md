# Sternkarte: Warp-Effekt am Schiff

## Ziel und Ursache
Die bisherige kreisfoermige Ladeblase soll durch eine ansprechendere Raumschiff-/Warp-Animation ersetzt werden. Die sichtbare Flug- und Ladeinformation bleibt erhalten. Der Nutzer wuenscht ausserdem, dass das grosse Planetenhex den alten kleinen Orbitmarker ersetzt; diese unabhaengige Bedienkorrektur wird separat bearbeitet.

## Umfang und Besitz
Nur die Darstellung auf der Sternkartenleinwand aendern: eine schmale, in Flugrichtung ausgerichtete Energiehuelle mit bewegtem Schweif um die bestehende Schiffssilhouette. Der bestehende Reisebesitzer liefert Richtung, Phase und Fortschritt; UI erzeugt keine neue Flugwahrheit. Der bestehende Ladehinweis bleibt lesbar; bei reduzierter Bewegung steht der Effekt still. Kein neues Gameplay, keine Anpassung der Reise- oder Treibstoffregeln.

## Vorlage und Akzeptanz
Eigene 2D-Zielvorlage `docs/art/warp_20261202/warp_ziel.png`, erzeugt mit OpenAI-Bildgenerierung am 02.12.2026: kleiner elfenbein-/petrolfarbener Dropship in laenglicher cyanfarbener Energiewelle mit feinen Schweiflinien auf dunkler Sternkarte; SHA-256 `ed00dff1bbe24a162a4f0296ef8d500ccc2ccb29712005ea1d8de66028f2faf4`. Dies ist ein Konzept, keine native Aufnahme. Der Effekt wird als leichtgewichtige native 2D-Animation umgesetzt; die vorhandene Schiffsgrafik bleibt die tatsaechliche Schiffsdarstellung.

Fortschritt, Flugrichtung, mehrere Schiffe und Ladeanzeige pruefen; reduzierter Modus ohne zeitabhaengige Bewegung. Vergleich in echter Godot-Sternkarte bei gleicher Kamera, mit Bewegung und reduziert. Bestehende Orbit-/Kartentests sowie gezielten Geometriepruefer ausfuehren. Bilder und Ursachen fuer Abweichungen zur Vorlage dokumentieren.

## Dateien und Risiken
`scripts/ui/star_map_canvas.gd`, gezielter Verifier, diese Taskdatei und Vorlage. Die Zeichengeometrie darf Schiffsmarken, Kartenlabels oder Mausklicks nicht blockieren. Performance bei mehreren Schiffen begrenzen; keinerlei neue Assets oder SceneTree-Rebuilds pro Frame. Visuelle Abnahme nur anhand nativer Aufnahmen und Bewegung beurteilen.

## Vorlage und erster nativer Kandidat
Bildgenerator-Prompt: "Create one clean concept reference for a 2D top-down science-fiction strategy game starmap warp effect, NOT a spaceship design. Show a tiny clear warm-ivory and deep-petrol arrow-shaped dropship at center, traveling upward-right inside a streamlined elongated asymmetric cyan/teal energy wake, thin luminous curved layered streaks trailing backward, subtle warm amber highlights, little pinprick particles, elegant restrained energy lens not a circular bubble. Dark navy starmap background with faint hex grid. Painterly frontier science fiction art direction, clean legible silhouette at small size, nonphotorealistic polished game UI, no lettering, no logo. One image, landscape." Keine Eingabebilder. Die Vorlage ist ein Gestaltungsziel und kein importiertes Modell.

Die Huelle wird nativ als wenige flache, schiffsausrichtige Polygone und Stroemungslinien gezeichnet; die Schiffssilhouette stammt weiterhin aus der vorhandenen Anwendung. Fortschritt steht als Prozenttext und Linie in derselben Kapsel. Die Geometrieprobe besteht 6/0, darunter Richtung, Bewegung und zeitunabhaengige reduzierte Bewegung. Native Forward+/D3D12-Aufnahmen, 1280×720, Fortschritt 50 %, zeigen Gesamtansicht und 3x-Kamera, normal und reduziert. Sie zeigen eine deutlich einfachere, transparente Linieninterpretation der weich gemalten Zielvorlage; visueller und zeitlicher Feinschliff bleibt gegenueber der Vorlage erkennbar. Ein vollstaendiger interaktiver Spieltest und GPU-Leistungsmessung sind nicht behauptet.

- `warp_native_0.png` SHA-256 `61dc16dcd928c310bf6c0f6ece18426e36d6f0bd70449ad18eac8a1060216aae`
- `warp_native_1.png` SHA-256 `44239e9230531797a1d3010745824788589595ef5b6e21a35a17bcbb06b635f2`
- `warp_native_zoom_0.png` SHA-256 `753d3c020791a47df6236765765185ecc36cebc7f1c14f40307c90d64810fb82`
- `warp_native_zoom_1.png` SHA-256 `0ae9955e1b9f0335ca320e46a2e67d24c3e2b609a919d7cbb7668a25f4a17e27`

Integrierter Nachlauf vor dem Orbitmarker-Umbau: `star_map_o9_verifier` 218/0, Prozesscode 0, keine Engine-/Skriptfehler oder ObjectDB-/Ressourcenwarnungen im Lauf. Die sechs Geometrie-/Animationspruefungen bestanden ebenfalls. Diese Befunde pruefen den Effekt und die bestehende Bedienung; der vom Nutzer gewuenschte neue Orbitmarker und das Boерner-Hintergrundbild sind gesondert in Arbeit.
