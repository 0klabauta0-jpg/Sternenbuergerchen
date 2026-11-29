# A4 Schritt 5: Tiefflug umfliegt Massive (Bericht, 29.11.2026)

Zweig `task/gelaende-a4-umfliegen-20261129` (Baum tanker, auf A4-Stand 2346328f6, nicht gepusht). Entwurf: Abschnitt C in `plan-massive-a4-20261129.md`; Björns Entscheidung 29.11. 12:20: letzte Strecke über dem eigenen LZ-Massiv ungedeckt, sonst umfliegen; Umweg über 1,6-fach: überfliegen.

## Ergebnis
Der Pfad „tief“ fliegt jetzt um Massive herum, wenn die Rechnung die Massiv-Einteilung bekommt. Ohne Massiv auf dem Weg bleiben die Messpunkte genau wie vorher. Liegt die LZ auf einem Massiv (Hauptplateau oder Terrasse), ist die letzte Strecke über diesem Massiv ungedeckt. Ist der Umweg länger als das 1,6-fache der Geraden (oder gibt es keinen Weg), wird wie heute überflogen. Die Spieloberfläche zeigt davon noch nichts: der Controller ist gesperrt, siehe „Offen“.

## Was gebaut ist (`scripts/mission/air_defense_approach_plan.gd`)
- `approach_route(start, lz, is_no_fly, allowed, options)`: gerade Linie zuerst prüfen. Trifft sie kein gesperrtes Feld, kommt genau `approach_samples` heraus (gleiche Messpunkte wie vorher). Sonst A* über Sechsfelder (feste Gleichstandsregel: kleinstes f, dann kleinster Rest-Abstand, dann kleinster Index; Nachbarn in fester Reihenfolge, kein Zufall), danach Strecke straffen, dann alle 4 Felder ein Messpunkt, letzter Punkt = LZ.
- `approach_route_for_layout(start, lz, layout)`: Flugverbot = jedes Feld eines Massivs (Halde, Krone, Wände, Randfelder und Oberseiten aller Terrassen, auch Kulisse). Ausnahme: das Massiv, auf dem die LZ steht, darf überflogen werden.
- Flughöhe über dem LZ-Massiv: `lifted_ground` hebt die Bodenhöhe des Schiffs über allen Feldern dieses Massivs auf mindestens die LZ-Höhe (Terrassenhöhe). Mit dem Tiefflug-Abstand 1 fliegt das Schiff in Terrassenhöhe + 1. Das Gelände für die Sichtlinie bleibt die echte Karte; das Schiff liegt aber über jedem Feld des Massivs, deshalb sperrt dort nichts mehr (ungedeckt, sichtbar).
- `build_volleys` hat einen optionalen letzten Parameter `ship_ground_at` (leer = wie bisher). `approach_volleys` und `resolve` lesen den neuen Eintrag `massif_layout` aus dem Kontext (fehlt er: altes Verhalten).
- Anzeige-Datenfeld: `plan.approach_route = {mode, reason, label, detour_fields, over_lz_massif}`. `label` ist „umflogen (+N Felder)“, „Massiv überflogen“ oder leer. Nur Datenfeld; es steht nicht in `plan.message`.
- Daten `data/combat/air_defense_units.json` → `approach_paths.paths.tief`: `"avoid_massifs": true, "max_detour_factor": 1.6`. Fehlen sie, altes Verhalten. Normal und Steil unverändert (kein Schalter in ihren Daten).

## Rückfälle (Überflug wie heute, alte Messpunkte, `label` „Massiv überflogen“)
- `detour_too_long`: Weg länger als 1,6 × Gerade.
- `no_route`: kein Weg gefunden, oder Start/LZ liegt selbst in einem gesperrten Massiv (Prüfung jedes Wegstücks).
Bei Überflug gilt die echte Höhe je Feld wie heute (keine Anhebung).

## Wie genau „feldgenau“ ist
Ein Wegstück gilt als frei, wenn es dem Mittelpunkt jedes gesperrten Feldes nicht näher kommt als der Umkreis des Sechsecks (0,578 Felder). So rutscht keine Feldecke durch (der erste Versuch mit reiner Feld-Zugehörigkeit ließ bei 3 von 3 Beispielen Ecken-Streifer zu; der Prüfer hat sie gefunden). Preis: der Weg hält mindestens ein halbes Feld Abstand zum Massivrand.

## Abweichung vom Entwurf
Der A*-Kasten wird nicht um Start und LZ gelegt (Start liegt oft 100+ Felder entfernt), sondern um zwei Punkte auf der Geraden: 60 Felder vor dem ersten und 60 Felder hinter dem letzten gesperrten Stück, Rand 60 Felder ringsum. Das Stück davor und danach ist die gerade Linie selbst. Rechenzeit: rund 50 ms für einen Umweg über 350 Felder.

## Prüfer
Neu `scripts/tests/air_defense_massif_route_verifier.gd` (76/0): alter Zustand (kein Hindernis, kein `massif_layout`, Daten ohne Schalter, Normal/Steil: gleiche Messpunkte und Salven); erfundener Berg (Weg um das Hindernis, kein Messpunkt und keine Strecke im Flugverbot bei 0,05-Feldern Abtastung, alle 4 Felder ein Punkt, letzter = LZ, gleiche Eingabe = gleicher Weg, Rückfall bei zu großem Umweg, Rückfall ohne Weg, Ausnahme eigenes Massiv, Gegenprobe: ohne Anhebung deckt der Berg einen Teil der Strecke, mit Anhebung nichts, Flughöhe = Terrassenhöhe + 1); Satelliten-Karte `maps/satellite_crash_site.json` mit den echten 29 Massiven (3 Fälle mit Weg um ein Massiv, Umweg höchstens 1,6-fach; Rückfall; LZ oben auf Hauptplateau und auf niedrigerer Terrasse, letzte Strecke ganz über dem eigenen Massiv, sonst kein Flugverbot berührt).
Erweitert: `air_defense_approach_plan_verifier` (56/0; Daten, GM02 mit Einteilung ohne Massive: gleiche Salven und Meldung für tief/steil/normal), `air_defense_engagement_verifier` (39/0; Umweg geht durch die Beschussrechnung, gleicher Samen gleiches Ergebnis), `air_defense_approach_landing_verifier` (26/0; Controller ohne Einteilung: kein Routentext). `air_defense_role_verifier` (76/0) betrifft die Luftrolle Luftschutz, nicht den Anflug; nur gelaufen, nicht erweitert.
Läufe (Kürzel u5a1 bis u5a3, Import 0 Fehlerzeilen): außerdem `approach_profile_rules_verifier` 80/0, `approach_profile_flow_verifier` 39/0, `campaign_first_sortie_player_path_probe` 56/0.
**Rot, aber nicht von diesem Paket:** `air_arrival_circle_verifier` 164/2 („Einsatz speichern geht nicht, mission_movement_pending“). Gleicher Lauf auf dem A4-Stand 2346328f6 ohne meine Änderung (u5a2): ebenfalls 164/2. Früher (27.11.) 161/0; die Ursache liegt im A4-Zweig, nicht im Anflug.

## Bild
`C:\dev\SternenBuergerchen-builds\gelaende-2026-11-29\a4\umfliegen\umfliegen_satellit_20261129.png`: Satelliten-Karte von oben, drei Anflüge (rote Linie = gerade, grün = Weg des Tieflugs, weiße Punkte = Messpunkte) und eine LZ oben auf einem Massiv. Erzeugt mit `tools/umfliegen_bild_a4.py` aus den Daten des Prüfers (`SB_A4_5_DUMP=<Datei>`).

## Offen / Vorschläge
1. **Controller anbinden** (gesperrt, ein anderer Bearbeiter arbeitet dort): in `_resolve_air_defense_on_approach` (~40418) den Kontext von `AIR_DEFENSE_PLAN.resolve` um `"massif_layout": MASSIF_LAYOUT.for_registry(registry)` ergänzen (`scripts/terrain/massif_layout.gd`, je Registry-Revision gecacht). Ohne diese Zeile fliegt das Spiel wie bisher.
2. **Anzeige vorschlagen**: `plan.approach_route.label` als Satz in die Karten-Rückmeldung (`_set_mission_dropship_card_feedback`) und in den Tooltip des Tief-Knopfes; „Massiv überflogen“ vor dem Landen auch als Hinweis bei der LZ-Wahl. Dazu Mehrkosten sagen: ein Umweg bringt mehr Messpunkte, also mehr Salven; dafür deckt das Massiv.
3. Das **Flugbild im Spiel bleibt gerade** (eigenes späteres Paket); es zeichnet die Wegpunkte (`plan.approach_route` trägt bisher nur Text, die Wegpunkte stehen in `approach_volleys(...).route.waypoints`).
4. Start im Massiv (auf der kleinen Karte möglich, wenn der Versatz in ein Massiv fällt) gilt als „kein Weg“, es wird überflogen.
5. Die Satelliten-Karte hat keine Flugabwehr-Fahrzeuge; die Prüfer setzen erfundene Stellungen. Echte Stellungen auf Massiv-Karten sind eine Frage der Karten-Gestaltung.
6. Commits tragen noch keine `Claude-Session:`-Zeile (die Kennung ist der Bearbeiter-Sitzung nicht bekannt); die leitende Sitzung kann sie beim Zusammenführen ergänzen.
