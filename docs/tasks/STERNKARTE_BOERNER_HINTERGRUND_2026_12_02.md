# Sternkarte: Boerners Systemhintergrund sichtbar und ausgerichtet

## Ziel und Ursache
Nutzerbeobachtung 02.12.2026: Das vorhandene Bild `art/orbit_backgrounds/sternkarte01.jpg` ist im nativen Sternkartenbild kaum oder nicht sichtbar. Sein zentrales Sonnengluehen soll mit der Kartensonne zusammenliegen. Der Pfad zeichnet mit Deckkraft 0,15 vor der 3D-Viewport-Ebene; welche Schicht den Eindruck verursacht, ist vor der Aenderung durch ein natives Vergleichsbild zu klaeren.

## Besitz und Umfang
Nur visuelle Sternkartenkomposition, Hintergrundtransformation und zugehoerige Tests. Kein neuer Gameplayzustand, keine Aenderung an Orbit-/Standortidentitaet, Eingaben oder Daten. Der Hintergrund bleibt an der Kartensonne verankert und folgt Verschieben/Zoom; keine Bilddehnung oder Abdunklung darf Lesbarkeit und Zielauswahl unnoetig beeintraechtigen.

## Akzeptanz und Risiken
Natives Vorher-/Nachherbild mit echter Kartenkomposition (Bilder, 3D-Viewport, Raster, Namen, Marker), messbarer Nachweis des sichtbaren Hintergrundbeitrags und der Ursache, Position des Bildsonnenzentrums bei Kamera/Zoom sowie sichtbares Bild bei Uebersicht und Ortszoom. Bestehende Kamera-/Orbit-/Textregressionen, keine Enginefehler, gegebenenfalls gebrochene Importpfade oder abweichende Exportressourcen offen dokumentieren. Keine vollstaendige Playtestabnahme allein aus Screenshots.

## Befund und Umsetzung
Die native D3D12-/Forward+-Probe mit echtem Canvas, Karteninhalt und transparentem 3D-Viewport belegt den vorhandenen Beitrag des Bilds: bei 0,15 Deckung veraendern sich gegen die ansonsten identische Aufnahme ohne Bild 906.264 von 921.600 Pixeln, im Mittel RGB 13,58/8,80/5,99 von 255. Die alte Darstellung war daher nicht durch den Viewport verdeckt, aber dunkel; der 3.280 Pixel grosse Bildausschnitt zeigte zudem nur einen mittleren Teil des Bilds.

Der Deckwert betraegt nun 0,65 und die gewuenschte Kantenlaenge 400 Karteneinheiten. Die quadratische Flaeche bleibt mit ihrer Mitte auf der projizierten Kartensonne; bei Minimalzoom oder Verschieben vergroessert eine Mindestgroesse sie gerade so, dass die gesamte Ansicht gedeckt bleibt. Dabei kann sich der Bildmassstab an dieser Grenze beim Verschieben aendern; das ist eine visuelle Anpassung, kein Simulationszustand. Beim Ortszoom kann die Sonne ausserhalb des Bildschirms liegen.

## Lokale Pruefung
- Neue Geometrieprobe: vor Aenderung 14/3 (Deckkraft und Abdeckung beim Verschieben/Zoom), nachher 17/0; prueft Sonnenverankerung, quadratische Proportion und Abdeckung bei Uebersicht, Minimalzoom, extremem Schwenk, Ortszoom und Fenstergroesse.
- Native Bilder 1280x720: Uebersicht, Minimalzoom und Ortszoom mit Hintergrund und Vergleich ohne; keine Enginefehler. Visuell sind Nebel/Sonnenhof erkennbar, Marker, Routen und Beschriftungen lesbar. Bildbeitrag nachher Uebersicht durchschnittlich RGB 32,24/21,18/16,07; Minimalzoom 18,83/13,29/11,27; Ortszoom 41,93/24,01/17,89. Diese Bilddifferenzen sind keine automatisierte Usability-Abnahme.
- Kamera 29/0 und grosses Orbit-Hex 16/0, ohne Fehlerzeilen.
- Die Probe des Integrationsagenten an einem frueheren Zwischenexport im leeren Projekt mit `--main-pack` ergab ResourceLoader.exists=true und erfolgreiches Laden der importierten JPEG-Textur. Der finale Export nach dieser Aenderung bleibt separat zu pruefen; eine vollstaendige manuelle Spielabnahme ist nicht ersetzt.
- Lokale Bildbelege unter `%TEMP%/sb_borner_before/overview_shown.png`, `%TEMP%/sb_borner_after_shown.png`, `%TEMP%/sb_borner_min_fixed_shown.png` und `%TEMP%/sb_borner_zoom_shown.png`; die Probe kann sie reproduzieren.
