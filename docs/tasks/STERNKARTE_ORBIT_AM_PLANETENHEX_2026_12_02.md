# Sternkarte: Orbit am grossen Koerper-Hex waehlen

## Ziel und Ursache
Nutzerkorrektur 02.12.2026: Der kleine alte OM-Marker neben dem Himmelskoerper entfaellt. Das grosse Planeten-/Mond-Hex uebernimmt exakt dessen Orbitziel und Bedienung. Gegenwaertig werden beide gezeichnet und der kleine Marker hat beim Klick Vorrang.

## Besitz und Umfang
Die Sternkarte bleibt reine Auswahlprojektion; bestehende Orbit-/Marker-IDs und Ownerfreigaben bleiben unveraendert. Linksklick auf das grosse Hex zeigt die zugehoerige Orbitvorauswahl, ohne Reise zu starten; Doppelklick und Kontextklick behalten bestehende Bedienvertragsgrenzen. Orts- und Schiffsmarker sowie freie Dragflaechen bleiben bedienbar. Kein Aendern des Warp-Zeichenpfads, keine neuen Reise- oder Kampagnenzustaende.

## Grundlagen und Akzeptanz
`docs/dev/starmap_smart_mobile_contract.md`, `docs/dev/orbit_quantum_travel_contract.md`, `scripts/ui/star_map_canvas.gd`. Alte kleine OM-Zeichnung und ihr Hit-Ziel fehlen; sichtbares Koerper-Hex trifft dieselbe autorisierte Orbit-ID einschliesslich bestehendem Alias. Bei Ueberlagerung behalten Schiff, Ortsmarker/-schild und grosse Koerper-Hex ihre ausdruecklichen Prioritaeten; gesperrte Ziele erzeugen keinen unautorisierten Reisebefehl. Einzel-/Doppelklick, Rechtsklick, Zoom, Verschieben und mehrere Koerper sowie Vergleich echter Vorher-/Nachherbilder. Verifier in Wegwerfprofil, Loggrenzen und Fehlerszenarien dokumentieren.

## Risiken und Pruefung
Die fruehere vertragliche Kartenanzeige eines separaten OM-Markers wird durch diese neuere Nutzerkorrektur ersetzt; Baumaktionen bleiben unveraendert. Orbitnamen und mittige Koerper koennen sich optisch oder in der Treffergeometrie ueberschneiden. Fehlende GPU-/Interaktionsabdeckung transparent ausweisen.

## Umsetzung und Pruefung
Das grosse Koerper-Hex ist jetzt das einzige Orbit-Trefferziel; separate kleine OM-Flaeche und ihr Icon werden nicht mehr gezeichnet. Der Alias `orbit_marker_at` verweist auf dasselbe grosse Hex. Die bestehende Freigabe und `orbit_previewed` bleiben erhalten. Rechtsklick wird erst beim Loslassen als Vorauswahl behandelt, damit Rechtsziehen ueber dem vergroesserten Trefferbereich weiterhin die Karte verschiebt. Schiff und Ortsschild behalten ihre bisherigen Vorrangregeln; Doppelklick zoomt wie zuvor.

Gezielte Probe Rot 2/10 → Gruen 16/0 ohne Enginefehler, u. a. alle fuenf Koerper, vier alte Punkte ohne sonstige Hex-Ueberlagerung, Links-/Rechtsklick, Rechtsziehen, ueberschneidende Schiffsmarke, gesperrtes Ziel und Doppelklick. Kamera 29/0, Rechtsklick 1/0, echter Kursvorschaupfad 69/0, O9 218/0 und Smart Mobile 146/0 ohne Fehlerzeilen. Der umfassende Grafikpruefer bestand 519/0 ohne Fehlerzeilen in einem eigenen zuvor vollstaendig importierten Worktree mit exakt dem Kandidaten-Canvas und angepassten Pruefer; der erste Lauf im neuen Worktree war wegen fehlender eigener GLB-Extraktionsdateien 513/6 mit Enginefehlern und gilt nicht als Freigabe. Fuer Schrift-/SVG-Metadaten wurden Source-Hash und bereits vorhandener eigener Importcache geprueft. Rohlogs lokal `%TEMP%/sb_planet_orbit_*`.

Vier echte Forward+-/D3D12-Bilder mit reduzierter Bewegung, Uebersicht und Ortszoom (1280×720 Ausgabe) ohne Enginefehler verglichen und visuell geprueft: kleine orbitale Zeichen entfallen, grosse Koerper-Hex und Beschriftungen bleiben. Beispielbilder liegen in `docs/performance/review_20261202/planet_orbit_*.png`. Dies ist keine vollstaendige manuelle Kampagnenrunde.
