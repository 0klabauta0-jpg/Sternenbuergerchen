# Anflugvorbereitung: wartende Coroutine beim Abbau freigeben

## Ziel und Ursache
Eine Ansicht kann während der asynchronen Terrain-Einrichtung entfernt werden. `render_map` hält dabei die Tile-Liste über einen Await; `_exit_tree` invalidierte zwar die Generation, weckte aber das erwartete Signal nicht. Verbose-Gegenprobe: 131072 RefCounted-Tiles und `terrain_tile_data.gd` bleiben beim Freigeben in Phase `field` zurück. Ein Wecksignal nach Generationswechsel gab sie in der isolierten Probe frei.

## Umfang und Besitz
Der Terrain-View weckt beim Verlassen des Trees nach Invalidierung der Generation wartende Einrichtungsschritte. Bestehende Prüfung der Generation muss die Fortsetzung verweigern; asynchrone Worker verbleiben beim vorhandenen Orphan-/Drain-Besitzer. Keine Wartezeit auf laufende Worker im Cancel-Frame, keine Veröffentlichung alter Daten oder Änderungen an Karten/Spielwerten.

## Akzeptanz
- Wartender Schritt kehrt beim View-Abbau mit false zurück, auch bei erneutem synchronem Signal; keine Veröffentlichung oder Wiederaufnahme alter Generation.
- Echte Cancel-, Stale-, Handoff- und vollständige Anflugpfade erhalten Verhalten und holen Worker ab.
- Verbose-Rot-/Grünproben nennen Tile-/Ressourcen- und verbleibende StringName-Reste gesondert. Keine allgemeine Leakfreiheit oder Performancefreigabe behaupten.

## Dateien und Risiken
`scripts/terrain/terrain_map_3d_view.gd`, ein kleiner Lebensdauerverifier und diese Taskdatei. Signal kann synchron fortsetzen: Reentranz sowie Abbruch vor/nach laufenden Worker-Jobs gezielt prüfen.

## Belege 03.12.2026
Basis `d084723b7`; eigenes Profil je Lauf. Unveränderter voller Anflug 31/0 meldete 262144 RefCounted-Tiles und eine Ressource `terrain_tile_data.gd`; Flow-only 16/0 131072 Tiles. Isolierter Feldvergleich 3/0 ohne ObjectDB-/Ressourcenrest, isolierter Abbau während `field` 3/0 mit 131072 Tiles. Wecken nach Generationswechsel vor dem Freigeben beseitigte diese Reste; die endgültige Implementierung erreicht in demselben isolierten Fall 3/0 ohne ObjectDB-/Ressourcenrest. Die separate Diagnosekopie veraendert nur den Umfang der Teilprobe, nicht Produktionswerte.

Der Verifier wartender echter Views ist rot 1/3 mit zwei geleakten `GDScriptFunctionState`, gruen 6/0 ohne ObjectDB-/Ressourcenmeldung: zwei wartende Schritte lehnen die alte Generation ab, synchroner Reentry startet nichts und eine wieder eingehängte Ansicht funktioniert erneut. Bestehende Nachbarn: Cancel 6/0, tatsächlicher Handoff 85/0, Resource-Preload 5/0, zwei Views 6/0 und Resource-Lifetime 12/0. Letzter voller Anflug 31/0, 58/58 Netze, Exit 0, keine ObjectDB-/Ressourcen-/Scriptfehler; vier UID-Fallbacks und zwei unbeanspruchte StringNames. Ein vorheriger Volltest und die Resource-Preload-Probe zeigten je einen separaten RefCounted-Rest mit Refcount 0; allgemeine Leckfreiheit ist nicht belegt. Keine Leistungsmessung bei paralleler Last.

Logs `%TEMP%/sb_p8_approach_verbose_20261203.log`, `sb_p8_approach_flow_verbose_20261203.log`, `sb_p8_field_verbose_20261203.log`, `sb_p8_stale_second_20261203.log`, `sb_p8_stale_fixed_20261203.log`, `sb_p8_exitwake_red_20261203.log`, `sb_p8_exitwake_reentry_b_20261203.log`, `sb_p8_approach_final_20261203.log` und `%TEMP%/sb_p8_valid_review_p2_*.log`.

## Unabhaengige Integrationspruefung
Auf Integrationsstand `c1986677b` bestand der echte View-Lebensdauerpruefer in frischem Temp-Profil mit 6/0 und Exit 0; im ausfuehrlichen Godot-Log keine ERROR-, WARNING-, ObjectDB- oder Ressourcenrestmeldung. Protokoll `%TEMP%/sb_p8_wake_independent_056479f377274671ba727ba20a60746d/wake.log`. Der separat beobachtete einzelne RefCounted-Rest anderer Laeufe bleibt offen.
