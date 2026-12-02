# Headless-Lebensdauer bei Ladezeitmessung (02.12.2026)

## Ziel, Ursache und Umfang
Der Ladezeitdienst wartete auch kopflos auf `RenderingServer.frame_post_draw`, obwohl Headless kein Bild zeichnet. Der ausgelassene Zeitmesspunkt soll keinen wartenden Signalzustand hinterlassen. Die Fenster-Variante wartet weiterhin auf das wirkliche Bild. Keine Aenderung an Szenenwechsel, Simulation oder der sichtbaren Zeiterfassung.

## Besitzer und Akzeptanz
`scripts/ui/scene_loading_service.gd` besitzt die optionale Messung; der Metafluss ruft sie auf. Im Headless-Aufruf muss die Methode unmittelbar zurueckkehren und darf keinen Bildzeitpunkt vortaeuschen. Im Windows-Fenster muss die Messung nach einem echten `frame_post_draw` erfolgen. `scripts/tests/review_loading_draw_wait_verifier.gd` prueft beide Faelle.

## Lokale Pruefung und Grenzen
Wegwerf-APPDATA, Godot 4.6.2: Headless vor Fix Exit 1 (`finished=false`, ObjectDB-Warnung), danach Exit 0 (`finished=true`, kein Messereignis, keine ObjectDB-Warnung). Windows/OpenGL-Fenster nach Fix Exit 0 (`drawn=true`, `recorded=true`). Vollstaendige Protokolle `%TEMP%/sb_loading_draw_red.log`, `%TEMP%/sb_loading_draw_green.log`, `%TEMP%/sb_loading_draw_window.log`. Der unabhaengig in umfangreichen Szenen beobachtete Rest von zwei unbenannten RefCounted-Instanzen ist damit noch nicht kausal geklaert; dazu dient ein erneuter echter Restorelauf.
