# Polisa: angedocktes Stationshex auf der Sternkarte

## Ziel und Ursache
Nutzerkorrektur 02.12.2026: Polisa/Port Olisar ist eine Station mit eigener Space-Map. Ihr Orts-Punkt soll in einem kleinen Hex liegen, das sichtbar am grossen OM-Hex ihres Planeten Eldaron angedockt ist. Normale Planeten bleiben ueber ihr grosses Hex bedienbar.

## Besitz und Umfang
Nur Sternkartenprojektion und Bedienung: vorhandene `polisa`-Ortsidentitaet, Verfuegbarkeits- und Reisekontrakte bleiben unveraendert. Das kleine Hex folgt dem grossen Hex beim Zoom und Verschieben, enthaelt denselben existierenden Ortsmarker und ist mit polygongetreuem Hitbereich separat anklickbar. Keine duplizierte Gameplaywahrheit, keine neue Karte, kein geaenderter Orbit-/Reisevertrag.

## Akzeptanz und Risiken
Natives Vorher-/Nachherbild mit Planet, Station, Punkt und Schild, bei Gesamtansicht und Zoom. Echtes Stationsziel und grosses Planetenhex bleiben bei Links-/Doppelklick und vorhandenen Verfuegbarkeitsregeln getrennt erreichbar; Rand, Ueberlappung mit Schiff/anderen Markern, Tooltip, Schwenk und Zoom pruefen. Keine unsichtbare rechteckige Klickflaeche darf dem Planetenhex Raum stehlen. Betroffen Sternkartencanvas, lokaler Verifier und Smart-Mobile-Contract; Bedienergebnis unter echtem UI belegen, keine pauschale Kampagnenabnahme aus Fixture.

## Umsetzung und lokale Pruefung
Das kleine Stationshex schliesst rechts mit gemeinsamer Kante an das Planetenhex an. Der bestehende Polisa-Punkt, der native Stationskoerper, der polygongetreue Button/Hoverbereich und ein rechts angeordnetes Schild mit feiner Verbindungslinie beziehen sich auf dieses Feld. Der Stationskoerper erhaelt nur eine visuelle Anzeigeprojektion; die urspruengliche Karten-/Reiseposition im Weltbesitzer bleibt unangetastet und wird bei fehlendem Ortseintrag wieder angezeigt. Bestehende Standorte und Schiffe behalten ihre Identitaet; ein ueberlappendes Schiff hat Klickvorrang. Bei extrem wenig Platz muss das Schild innerhalb des sichtbaren Bereichs eingepasst werden.

Der gezielte Rotfall fehlte das Feld; danach **19/0** ohne Fehler-/Warnzeilen: echte GUI-Klickzustellung an Station und Planet, polygonale Randbereiche, Schiffsueberlagerung, Hover, deaktivierter Fernziel-Doppelklick, Beschriftung/Anker, Zoom, Verschieben, visuelle 3D-Position und Ruecksetzen. Bestehende Orbithex 16/0, Kamera 29/0, Orts-Doppelklick 50/0, Smart-Mobile 146/0 und O9 218/0, ohne Fehler-/Warnzeilen. Ein erster Smart-Mobile-Anlauf ohne Wegwerfprofil wurde korrekt verweigert und ist kein Testbeleg; der angegebene Lauf erfolgte mit isoliertem Profil.

Native Forward+-Aufnahmen mit echter Karte, Sonne, Planeten und Ortsmarkern: `%TEMP%/sb_polisa_right_overview_line.png` und `%TEMP%/sb_polisa_right_zoom_line.png`; persoenlich visuell kontrolliert. Diese Belege ersetzen keine vollstaendige manuelle Kampagnen- oder Exportabnahme.
