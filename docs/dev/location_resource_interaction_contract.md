# Ortsressourcen — begrenzter Mining-/Salvage-Slice

Stand 10.11.2026. Satellitenauftrag, Erzader und Wrack sind drei voneinander
unabhaengige Besuchsgruende. Nur die vorhandenen beiden Auftragssteps bestaetigen
den Satellitenauftrag; Ressourcenentnahme erfuellt keinen dieser Steps.

`data/singleplayer/location_resources.json` definiert stabile site_id, Ertrag,
Werkzeug, Dauer, Interaktionsradius und Entdeckungsradius. Erster Inhalt:
A-Benit-Ader mit acht Benit, vier Sekunden und Miningwerkzeug; groesseres Wrack mit acht
Bergungsgut, sechs Sekunden und Bergungswerkzeug. Eine Entnahme leert jeweils
diese kleine Quelle. Das ist keine vollstaendige Berufssimulation.

SingleplayerSupplyState besitzt je Ort genau einen LocationRuntimeState fuer
Restbestaende, Entdeckungen und Ertragsbelege. Die lokale Szene benutzt denselben
Owner; Sicht-, Trupp- und Jobwechsel erzeugen keinen zweiten Vorrat. Supply speichert
diesen Zustand zusammen mit den Containern auch im sicheren Basischeckpoint.
Alte Saves ohne Ortsressourcen starten diese neuen Quellen erstmalig; bestehende
Items, Credits und Belege bleiben unveraendert. Neue Werkzeugangebote duerfen alte
unveraenderte Angebote ergaenzen; abweichende alte Preise/Definitionen bleiben
weiterhin ein Restorefehler.

Entdeckung erfolgt durch eine lebende tatsaechlich aktive lokale Person in
384 Welteinheiten bei freier Terrain-Sichtlinie. Vorher keine Ressourcenziele in
Auswahlliste, Weltlabels oder Ortsmarkern. Sichtbare Landschaft bleibt davon
unabhaengig. Ein entdecktes Vorkommen bleibt dem laufenden Spiel bekannt.

Anwendung benutzt den vorhandenen zeitgesteuerten Use-Befehl. Der Runtimepfad
prueft Person, lokalen Ort, Entdeckung, Distanz96, abgeschlossene Dauer und ein
echtes Werkzeug in ihrem Rucksack erneut vor dem Commit. Miningwerkzeug und
Bergungswerkzeug sind konkrete Inventaritems ohne eigene Kampf-/Ruestungswirkung.
Kampagne beginnt ohne Miningwerkzeug; der Blueprint folgt nach Mission 3. Der freie Skirmish besitzt Werkzeugbestand. Nachkauf im Kampagnenmodus erst nach Freischaltung.

Ertrag geht in den Rucksack der ausfuehrenden Person. Vor Entnahme werden freie
Kapazitaet und Bestand geprueft. Volles Inventar, fehlendes Werkzeug oder Abbruch
verbrauchen nichts. Eine erfolgreiche Anfrage/Quelle liefert genau einmal.
Zum Umladen in ein gelandetes eigenes Schiff muss die Person physisch innerhalb
128 Welteinheiten am Schiff sein. Kein Basislagerzugriff vom fernen Ort und kein
Ferngriff auf andere Schiffe. Ausruestungstausch im Feld bleibt gesperrt, solange
der aktive Unit-Loadoutowner dafuer nicht angebunden ist; Transfers sind erlaubt.

Pruefung: Ertrag/Bestand zusammen erhalten, Retry und zweiter Besucher duplizieren
nichts, Kapazitaetsfehler unveraendert, Job unabhaengig, sicherer Checkpoint behaelt
Restbestand. Native getrennte Routen zeigen die drei Besuchsgruende.

## Integration der Fünf-Missionen-Kampagne
Benit A/B auf Satellitenkarte, A/C am Außenposten; Wrack bleibt eine zusätzliche Salvagequelle. Genau ein dauerhafter LocationRuntimeState je Ort gehört Supply. Der lokale LocationResourceRuntime und die vorhandenen Welt-Use-/GO-Targets verwenden denselben Bestand; das Ressourcenpanel ist ein weiterer Commandzugang. Beide Wege prüfen lebende lokale Personen, Sichtlinie, Werkzeug, Dauer und Kapazität. Beide entnehmen aus demselben Vorrat. Checkpoint-Projektionen dürfen keinen zweiten Vorrat initialisieren. Die gespeicherten aktuellen Wrackkollisionen bleiben erhalten.

## Editorvorkommen an Kampagnenorten (02.12.2026)

`MissionSetup` liefert die validierten `resource_sites` des Szenarios an den Kampagnenadapter. Der registriert sie beim bestehenden `SingleplayerSupplyState` für den Ort; der `LocationResourceRuntime` benutzt denselben `LocationRuntimeState` für Entdeckung, Anzeige und Entnahme. Vorhandene Ortsvorkommen bleiben erhalten. Die zwölf Benitformen koppeln Farbe, Item-ID und Visual; das Visual erscheint erst nach Entdeckung. Mengenvorgabe, Drehung und Skalierung kommen aus den Szenariodaten.

Editor-Definitionen werden als optionaler Block `editor_location_resources` im Supply-Checkpoint gespeichert und vor den Restbeständen wiederhergestellt. Alte Checkpoints ohne diesen Block bleiben lesbar. Wiederholte Registrierung erhält entdeckte und abgebaute Zustände; dieselbe ID mit geänderter Definition wird abgelehnt. Entfernte Editorvorkommen bleiben als unsichtbarer Bestand erhalten, damit späteres Wiedereinfügen keine Quelle auffüllt. Ein Kartenwechsel, der nach dem bisherigen Vertrag einen Ort ausdrücklich zurücksetzt, entfernt auch dessen alte Editor-Definitionen.

Eine E2-ID entsteht derzeit aus der Rasterposition. Unterschiedliche Szenarien desselben Ortes dürfen dieselbe ID deshalb nicht mit abweichenden Definitionen belegen; ein solcher Konflikt wird abgewiesen. Die Vorkommen ersetzen keine bereits platzierten Kampagnenquellen. Manuelle Spielabnahme nach Editorplatzierung bleibt erforderlich.
