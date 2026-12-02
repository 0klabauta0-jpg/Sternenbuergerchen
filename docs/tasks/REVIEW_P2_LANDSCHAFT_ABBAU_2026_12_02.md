# Review Paket 2 Folge: Landschaftsarbeit beim Verlassen auslaufen lassen

## Ziel und Ursache
`TerrainMap3DView._exit_tree` wartet bisher synchron auf verworfene Landschafts- und Uebersichtsworker. Beim Verlassen einer Karte kann dadurch der Hauptthread auf weiterhin laufende Rechnungen warten. Zusaetzliche P2-Vorbereitungsjobs verwenden bereits die bestehende verwaiste Aufgabenliste.

## Besitz und Umfang
Verworfene Einzel- und Gruppenaufgaben ohne Szenenknoten an eine explizite, zeitlich begrenzte Auffangliste uebergeben; der vorhandene Hauptthread-Owner holt nur abgeschlossene Aufgaben pro Bild ab. Beim endgueltigen Szenen-/Anwendungsende darf der bestehende explizite `wait_all` die verbleibende Arbeit synchron bereinigen. Keine veralteten Ergebnisse in eine andere Karte uebernehmen, keine Nodes in Workerjobs und keine Aenderung von Simulation/Sicht.

## Grundlagen und Akzeptanz
Arbeitsplan Paket 2c, `REVIEW_P2_LANDSCHAFT_ANFLUG_2026_12_02.md`, `scripts/terrain/terrain_map_3d_view.gd`, `scripts/terrain/landscape_chunk_mesh.gd`, bisheriger `drain_orphan_pool_tasks` im `meta_layer_flow`. Ein echter View-Abbau mit noch laufenden Einzel- und Gruppenjobs darf nicht deren Fertigstellung abwarten, die Jobs muessen spaeter genau einmal abgeholt werden; `wait_all` und erneute Karte bleiben korrekt. Bestehende Anflug-/Abbruch- und Landschaftsdeterminismuspruefer nachziehen. Dies belegt nicht automatisch kostenfreie GPU-Ressourcenfreigabe; echte Render-/Bedienbarkeitsdauer gesondert messen. Status: offen.

## Kandidat und lokale Belege
Beim View-Abbau werden verworfene Landschaftseinzeljobs und Uebersichts-Gruppenjobs an den bestehenden statischen Auffangpfad uebergeben; der Ring loest seine Referenzen auf bereits gebaute SceneNodes. `drain_orphan_pool_tasks(false)` holt nur abgeschlossene Jobs, `true` wartet weiterhin bei endgueltigem Flow-Ende. Kein Workerresultat wird in einen neuen View uebernommen.

Gezielter Rotfall **0/1** (kein Auffangpfad fuer Gruppen), nachher **5/0**, Exit 0 ohne Fehler-/Warnzeilen: beim echten View-Abbau werden noch laufende Einzel-/Gruppenjobs uebergeben, die Ringreferenzen geleert und alle Aufgaben nach Fertigstellung bzw. bei `wait_all` abgeholt. `%TEMP%/sb_p2_teardown_red_final/engine.log`, `%TEMP%/sb_p2_teardown_green4/engine.log`. Bestehender Anflug-/Abbruchverifier nach Startfokus- und Abbauaenderung **26/0**, Exit 0, darunter Abbruch und 58/58 bitgleiche Netze; ObjectDB-Leckwarnung und eine beim Exit offene Ressource (`%TEMP%/sb_p2_final_p1/engine.log`). Kein belastbarer Nachweis fuer die Dauer der realen GPU-Ressourcenfreigabe oder eine komplett ruckfreie Rueckkehr.
