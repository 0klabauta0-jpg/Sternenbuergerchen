# Direkter Nehmen-Befehl in GM01

## Ziel

Ein regulärer Nehmen-Befehl ab dem Westdeck führt FT1 weiter in den gewählten Einsatzbereich, wenn eine Zwischenetappe blockiert. Der unveränderte GM01-Gegner muss aus der laufenden Simulation bekämpft werden können.

## Umfang und Verträge

Ursache am laufenden Hex-Navigationsowner belegen. Nehmen-Doktrin, Deckung, Waffenreichweite, Feuerregel und Autorität erhalten. Relevante Verträge sind fireteam_behavior_modes_contract.md, fireteam_runtime_execution_path_contract.md und gm01_frontier_map_contract.md. Die Karte und das Gegnerszenario sind Vergleichsgrundlage.

## Abnahme

Normaler Gefechtsstart, Landung Westdeck, Ausstieg, einmal Nehmen und GO. Fortschritt und erster FireEvent mit regulärem Gegner in der exportierten Windows-EXE nachweisen. Nur linkes sichtbares Fenster, getrenntes Profil. Bestehende Take-Doktrin und Hex-Bewegung regressionsprüfen.

## Risiko

Bei einem tatsächlich unerreichbaren Abschnitt darf eine Korrektur weder Ankunft vortäuschen noch einen fremden Hexplatz überschreiben.

## Diagnose und Nachweis auf der bisherigen GM01-Karte

In Etappe 25 wartet der Trupp auf Hex (-6, 16). Das Zielfeld ist begehbar markiert, hat aber keine legalen Nachbarkanten. Der autoritative Bewegungsowner liefert deshalb unreachable_target. Der Bewegungscontroller sucht bei abgelehntem Zwischenziel von der tatsächlichen Position aus bis zu vier legale Hex-Schritte ab. Andere Figuren, ihre Ziele und der Schiffsrumpf bleiben ausgespart. Die reguläre Ankunftsprüfung entscheidet weiterhin über den Etappenwechsel.

Der Windows-Export von ad05796a2 spielte den direkten Befehl mit normalem Spieltempo. Alle vier Personen stiegen am Westdeck aus. Einmal Nehmen und GO führte nach rund 231 Sekunden zum ersten Standard-Schuss von FT1 auf ground_defense_01, Treffer mit 40 Schaden. Das Godot-Fenster war vollständig auf DISPLAY2 links. Quellprüfungen: TASK_443 31/31 und Review Hex Use 64/64. Belege unter E:/sb-verification-20261204/gm01-take/native/.

## Sichtsektor beim Sichern eines Nehmen-Ziels

Auf der überarbeiteten Karte erreichte der Trupp den Bereich bei freier physischer Sicht. Die Sicherungspaare behielten beim Anhalten die Blickrichtung ihres letzten Wegsegments. Diese Richtung konnte nach einem seitlichen Umweg vom Zielsektor weg zeigen. Beim regulären Sicherungshalt während Nehmen richtet die Simulation das sichernde Paar auf den geplanten Zielsektor aus. Laufende Figuren folgen ihrem Weg. Sichtbogen, Sichtlinie und Kontaktlatenz werden am tatsächlichen Standpunkt und am bestätigten Blickwinkel ausgewertet.

Der gezielte Kontrolllauf weist die neue Richtung des Sicherungspaars bei festem Stand und die tatsächliche Ankunft des bewegten Paars nach. Der isolierte Headless-Lauf vom Hauptmenü mit einer direkten Nehmen-Folge löst einen echten Treffer aus. Dieser Diagnosepfad erhöht nach GO das Simulationstempo. Die Windows-Abnahme verwendet Spieltempo 1.

## Abnahme auf der endgültigen Kartenrevision

Der Windows-Export `bfe619898` enthält alle fünf Bodenkarten, die freigelegte südliche GM01-Route und den Blicksektor. Er bestätigt den regulären Menüstart, die Landung am Westdeck mit vier Operativen und genau einmal Nehmen plus GO bei Spieltempo 1. FT1 traf `ground_defense_01` nach 273,5 Sekunden mit einem Standardschuss für 42 Schaden. Die acht Gegner standen zu Beginn an den regulären Szenariopositionen. Das sichtbare Windows-Fenster war vollständig auf DISPLAY2 links. Die temporäre Test-Konfiguration wurde nach dem Lauf aus dem Paket entfernt. Belege und Bilder liegen in `E:/sb-verification-20261204/gm01-take/all-maps/native/`.

Die abschließenden Prüfungen ergeben GM01 Gelände/Picking 58/0, GM01 Deck und Historie 38/0, Standarddecks über alle Karten 130/0, regionale Skalierung 0 Fehler und zielgerichtete Hex-Nutzung 66/0. Aschental hat 50/0 für Gelände/Fingerprints und 48/0 für Landung, Werkstatt und Continue. Der breite Requisitenlauf enthält dieselben elf Polisa-Blockerbefunde wie der unabhängige Baseline-Lauf vor diesen Kartenänderungen.
