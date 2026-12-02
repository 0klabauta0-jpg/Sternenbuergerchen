# Sternkartenkörper und Vesper/Kestrel lesbar darstellen

## Ziel, Ursache und Umfang
Asterholm, Neralis und Mare Nostrum sollen einschließlich ihres OM-Hex größer dargestellt werden. Vesper wurde vom Kestrel-Ortspunkt und dessen Button vollständig verdeckt. Die vergrößerte Projektion betrifft nur die Ansicht; die Körperdaten, Positionen, Orbitkennungen und Reiseorte bleiben autoritativ und unverändert. Vesper erhält ebenfalls ein größeres OM-Hex; der Kestrel-Punkt samt Button weicht innerhalb dieses Felds nach rechts aus, damit der Mond und sein Orbit auswählbar bleiben.

## Akzeptanz und Prüfung
Echter Klick auf Kestrel wählt weiterhin `trade_outpost`, der auf die freigelegte Mondmitte weiterhin `glut_1b_orbit`. Übersicht und Zoom, reale Position und Nachbarpfade prüfen. Rotlauf vor Fix: Vesper/Kestrel 5/6 (6 fehlgeschlagene Prüfungen); danach 11/0. Weitere Prüfer: Körpergrößen 18/0, Polisa 19/0, Orbit 14/0, Kamera 29/0, Doppelklick 50/0, Smart-Mobile 146/0 und O9 218/0. Ein erster Smart-Mobile-Aufruf wurde vom Profilwächter mit fehlender Profilvariable verweigert und mit korrektem Wegwerfprofil erfolgreich wiederholt. Native Entwurfsvorschau zeigt Vesper/Kestrel getrennt; die weitere Gesamtanordnung dort ist als nicht spielbarer Entwurf gekennzeichnet.

## Dateien, Contracts und Risiken
`scripts/ui/star_map_canvas.gd`, `scripts/tests/review_asterholm_existing_size_verifier.gd`, `scripts/tests/review_vesper_kestrel_verifier.gd`. Bestehender Sternkarten-/Reisevertrag bleibt maßgeblich; die Markerposition ist eine Anzeigeentscheidung. Klicküberlappung weiterer Orte oder anderer Ansichtsgrößen ist über diese gezielten Regressionen hinaus nicht allgemein bewiesen.
