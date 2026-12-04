# GM01-Landevorschau im Windows-Build

## Ursache und Ziel

Das Standard-Starterdropship wurde ohne Modellkennung erzeugt. Die Landeflaechenpruefung des Hex-Owners kann dadurch keinen realen Schiffsrumpf binden. Die Vorschau soll GM01 von der Homebase aus bis zum Ausstieg und zur Bewegungsplanung fuehren.

## Umfang

Starterdefinition und Landevorschau in `scripts/meta/meta_layer_flow.gd`, bestehender Verifier `scripts/tests/task_1087_release_mission_lz_setup_readiness_pass.gd`. Die Bodenpruefung und die Besitzer des Flug- und Ausstiegszustands bleiben massgeblich. Karten und Spielstaende werden nicht migriert.

## Akzeptanz und Pruefung

Die Mission erhaelt die Cutlass-Kennung, akzeptiert ein vorgesehenes Landedeck und setzt das Fireteam mit regulaerer Bodenpruefung ab. Die Bewegungsvorschau hat Wegpunkte und GO ist bereit. Gezielter Source-Verifier und ein Lauf des exportierten Windows-Builds mit separaten Nutzerdaten. Einschlaegige Vertrage sind `gm01_frontier_map_contract.md` und `homebase_direct_dropship_flow_contract.md` unter `docs/dev/`.

## Risiken

Die Diagnosevorschau hatte Koordinaten der alten Karte fest eingetragen. Landedeck und Bewegungsziel muessen aus der aktiven Feldkarte ermittelt werden.

## Ergebnisse am 04.12.2026

- Vorher blockierte der Verifier beim Start des Drops. Das Dropship hatte eine leere Modellkennung.
- Danach bestand TASK_1087 alle 21 Prüfungen, einschließlich Cutlass-Kennung, vorgesehenem GM01-Landedeck und GO-Bereitschaft.
- Exportierte Windows-EXE von 3565ae763 mit separatem Profil geprüft. Regulärer Transfer, Anflug und Ausstieg liefen mit normalen Timern auf `gm01_pad_01`. Drei Figuren setzten ab, ein Wegpunkt war geplant und GO war bereit. Das sichtbare Fenster lag vollständig auf DISPLAY2 links. Build und Protokoll liegen unter `E:/sb-verification-20261204/gm01-landing/`.
- Im separaten First-GO-Deep-Link passierten Landevorschau und GO. Die nachgelagerte synthetische Gefechtsszene meldete weiterhin fehlende Reichweite/Sichtlinie und erzeugte kein Feuerereignis.
