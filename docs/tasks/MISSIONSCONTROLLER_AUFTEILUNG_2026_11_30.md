# Eigener Task für Opus · Den produktiven Missionscontroller aufteilen

> **Status 02.12.2026:** G1–G11 verlagert; Endstandsvergleich und Einschränkungen siehe Runde 3. Export-Unabhängigkeit und Hotpath-Profil bleiben offen.

> **Historischer Status 30.11.2026:** begonnen auf Branch `task/missionscontroller-aufteilung-20261130` (Basis main `3513a922b`, Reviewfixes N2/S1/S2 integriert). Phase A (Matrix unten) erstellt; Runde 1 (E1–E3) integriert und vorher/nachher belegt. R2a (G4) und R2b (G5) integriert; R2c (G6) nach Belegen bewusst nicht verlagert, Folgetask `MISSIONSSCHIFF_KARTEN_ARBEITSKOPIE_2026_12_01.md`. Gesamtaufteilung offen (G6–G11). Übernommen aus der Begleitdatei zum Reviewfix-Auftrag (`REVIEWFIXES_AUFTRAG_2026_11_30.md`).
> **Abhängigkeiten:** Startet erst auf dem integrierten Stand der Reviewfixes, insbesondere **N2** (Anflugstil/-pfad/Ankunftsmodus im Snapshot, Clientquittung), **S1** (Turmschützensitz aus HomebaseScreen in Personal-/Transport-Owner) und **S2** (Pilotenwahl `_pilot_stays_aboard_by_craft` in Transport-Owner/Checkpoint). Die Tabelle „Was verlässt den Missionscontroller?“ in `REVIEWFIXES_2026_11_30.md` ist die Eingangsliste für Phase A.
> **Während der Reviewfixes** sind nur die für den jeweiligen Befund nötigen Eingriffe in den Controller erlaubt.

**Projekt** SternenBuergerchen, Godot 4.6.2. **Arbeitsweise** Eigener Task, eigener Branch, konzentrierter Arbeitsgang. **Bezug** Reviewstand `cbc63dc49` vom 30.11.2026. Der passende Startpunkt für die Umsetzung ist der aktuelle integrierte Stand einschließlich der inzwischen abgeschlossenen Transport- und Netzwerkfixes.

## Ziel und Anlass

Der produktive Einstieg des Meta-Layers führt über `scripts/meta/meta_layer_flow.gd` zur Szene `scenes/tests/mission_reactivity_test.tscn`. Diese bindet `scripts/tests/mission_tactical_sandbox_controller.gd` und den separaten `mission_combat_loop_driver.gd`. Der Controller hatte am Reviewstand 41.087 physische Zeilen. Trotz des Verzeichnisses `tests` hängt das laufende Spiel von seinem Ressourcenpfad, seinen Methoden, seiner Node-Position und seiner Signalverdrahtung ab.

Teile den **Missionscontroller** entlang fachlicher Zuständigkeiten auf. Ziel ist ein dünner, kompatibler Szeneneinstieg. Er verbindet Eingaben, Commands, Lifecycle und Anzeige mit den bestehenden Runtime-Ownern. Pro fachlichem Zustand gibt es eine schreibende Quelle. Autorität, Zustandswechsel und Rückmeldung eines Spielvorgangs müssen sich anhand weniger klarer Einstiegspunkte verfolgen lassen.

Die Zeilenzahl erklärt die Größenordnung. Erfolg zeigt sich daran, dass ein Transportentscheid, eine eintreffende Hostquittung oder ein Szenenwechsel am zuständigen Objekt getestet werden kann und über die echte Spielszene weiterhin funktioniert. Der CombatLoopDriver, die Geländeansicht und der gesamte Meta-Layer sind Nachbarn mit Schnittstellen. Plane einen Umbau dieser Komponenten nur als eigenen Folgetask, wenn dafür ein eigenständiges Problem belegt ist.

## Einsatzzeitpunkt und Zuständigkeit

1. Erfasse, welche Reviewfixes integriert sind und ob Pilot, Turmschütze, Dropship-Snapshot oder verwandte Felder bereits einen neuen Owner haben. Übernimm die Tabelle „Was verlässt den Missionscontroller?“ aus den Fixberichten. Gleiche jede Zeile gegen den Code ab.
2. Prüfe aktive Worktrees und die aktuelle Oberflächenarbeit. Liegt eine der geplanten Controlleränderungen noch in einem fremden Zweig, sichere zuerst die Schnittstelle und stimme die zeitliche Reihenfolge ab. Nutze einen eigenen Worktree. Der Hauptcheckout kann währenddessen unverändert weiterlaufen.
3. **Verbindlicher Teamauftrag für Opus:** Führe die Aufteilung in einer eigenen Arbeitsphase mit Subagenten durch. Starte nach dem Basisabgleich zwei komplementäre Aufträge über das Agentenwerkzeug. Bei einem einzigen freien Platz vergib sie nacheinander. Du bist der Integrator und hältst die Schreibzuständigkeit für den Missionscontroller und seine Szenenverdrahtung in einer Hand. Du entscheidest über Ziel-Owner, Reihenfolge, Integration und Gesamtabnahme.
4. Lies `AGENTS.md`, Projektbrief, Architektur, Codex-Regeln, Implementierungsstatus und besonders `docs/dev/runtime_script_layout_contract.md`. Prüfe die einschlägigen Transport-, Hex-, Multiplayer-, Einsatz- und Speicherverträge vor der jeweiligen Extraktion. Halte den konkreten Zuschnitt in einer Task-Datei unter `docs/tasks/` fest.

## Modellwahl für diesen Task

- **Subagent für Zustandsbesitz und Umsetzung.** Erfasst für die erste gewählte Gruppe Felder, tatsächliche Schreiber, Lebenszeit und direkte sowie dynamische Aufrufer. Liefert Opus die Belege und einen Vorschlag für den Ziel-Owner. Nach deiner Entscheidung implementiert derselbe Agent die Übernahme in der zugewiesenen Owner-Datei. Du integrierst die Controllerseite.
- **Subagent für Verhalten und Kompatibilität.** Verfolgt unabhängig den zugehörigen echten Spielpfad, sichert das Ausgangsverhalten und übernimmt die gezielten Verifier für die neue Grenze. Prüft je nach Extraktion auch ENet oder Datei-Continue und meldet Abweichungen mit konkretem Aufrufer. Der Testcode dieses Agenten hat einen eigenen Schreibbereich.
- **Weitere Extraktionen.** Verwende das eingearbeitete Team weiter. Eröffne einen weiteren Lauf nur für eine fachlich getrennte Aufgabe mit eigenem Ergebnis. Halte je Extraktion Subagent, Modell, Reasoning, übertragene Felder und abgenommenen Verhaltenstest fest.

| Arbeit | Geeignete Besetzung |
|---|---|
| Aufrufer, Szenenpfade, Signalnamen, direkte Feldzugriffe und existierende Tests auflisten | Ein kleiner Lauf mit niedrigem Reasoning oder direkt `rg`/`git grep`. Inventuren thematisch bündeln. |
| Einen bekannten lesenden Adapter umleiten oder einen eindeutig spezifizierten Verhaltenstest ergänzen | Günstiges ausreichend fähiges Modell, niedrig bis mittel. Übergabe mit exaktem Aufrufer, Contract und Beispiel. |
| Lebenszyklus, transaktionales Restore, Host-/Clientgrenze, Besitz eines Zustands, Reihenfolge mehrerer Commits | Opus bzw. starkes Modell mit mittlerem bis hohem Reasoning. Bei unklarer Autorität direkt hoch einsteigen. |
| Einen widersprüchlichen Befund eingrenzen | Enger Auftrag an den bereits eingearbeiteten Bearbeiter. Wenn der erste Versuch die entscheidende Grenze verfehlt, übernimmt Opus oder eskaliert gezielt. |

Verwende die Modellnamen und Auswahlmöglichkeiten, die tatsächlich verfügbar sind. Eine grepbare Frage braucht keinen Agenten. Ein strukturelles Problem mit sechs kleinen, gleichartigen Analysen zu bearbeiten kostet mehr als eine gut begrenzte Untersuchung durch ein starkes Modell. Halte Ergebnisse kompakt im gemeinsamen Task fest, damit die nächste Extraktion auf gesichertem Wissen aufbaut.

## Phase A · Besitz und echte Einstiegspunkte kartieren

Erstelle eine Arbeitsmatrix nach **Zustandsgruppen und Spielvorgängen**. Sie ist der Arbeitsplan für die Durchführung. Sammle Methodenlisten maschinell; investiere die inhaltliche Prüfung in die Grenzen zwischen den Gruppen.

| Pro Zustandsgruppe festhalten | Beispiel für die Untersuchung |
|---|---|
| Felder und Semantik | Aktuelle Besatzung eines Schiffs, Entscheidung über die nächste Absetzung und lokal ausstehende Bestätigung sind drei verschiedene Zustände. |
| Heute schreibender Owner | Wer erzeugt den Zustand? Welche Methode ändert ihn tatsächlich? Wer darf überschreiben, bestätigen oder verwerfen? |
| Leser und Eintrittspunkte | Lokaler Auftrag, Spielerinteraktion, Hostcommand, Remote-Snapshot, Checkpoint, Tutorial, zweite Mission, Diagnose und Verifier. |
| Identität und Lebenszeit | Gilt der Wert pro Person, Trupp, Schiff, Team, Ort, Szene oder Session? Was passiert bei Szenenabbau, neuer Ortsinstanz und Rejoin? |
| Zuständiger Ziel-Owner | Bestehende Komponente und konkretes API nennen. Falls eine neue Komponente nötig ist, ihren Auftrag, ihren Lebenszyklus und ihre Grenze in wenigen Sätzen bestimmen. |
| Kompatibilität | Alte öffentliche Methode, NodePath, Signal, RPC-Endpunkt, serialisierter Feldname und Verhalten, auf das heutige Aufrufer angewiesen sind. |
| Nachweis | Ein vorhandener Test oder ein kleiner neuer Regressionstest, der genau diese Übergabe über einen normalen Spieleinstieg beobachtet. |

Verfolge auch indirekte Zugriffe. Suche in GDScript nach `call`, `get`, `set`, `Callable`, Signalen und Metadaten; in Szenen nach Ressourcen- und Nodepfaden; in Checkpoints nach Feldlisten, Capture, Prepare, Validate und Publish. Prüfe die direkte Verdrahtung der produktiven Testszene. Die Suche nach dem Methodennamen allein übersieht stringbasierte Aufrufer.

Kandidaten aus dem Review, am aktuellen Stand zu bestätigen:

- Befehle an Missionsschiffe, Anflugentscheidungen und der Übergang zwischen bestätigtem Hostzustand und ausstehender Clientquittung.
- Transport, Ein-/Aussteigen, Sitzbelegung und die Grenze zwischen gegenwärtiger Besatzung und Regeln für die nächste Landung.
- Einsatz- und Transportcheckpoint, vorbereitete Kandidaten, Wiederherstellung sowie Sichtbarkeit für Beobachter während der Veröffentlichung.
- Befehlsweitergabe an Trupp-/Bewegungsruntime, Karten- und Terrainabfragen sowie Rückmeldungen über blockierte Aktionen.
- Auswahl, Feedback und Anzeigeprojektionen mit lokalem, kurzlebigem Zustand.
- Szenenaktivierung, Rückkehr, Aufräumen und die Lebenszeit von Signalen, Timern, wartenden Aktionen und referenzierten Nodes.

Das sind Untersuchungskandidaten. Übernimm die tatsächlich im Controller gefundenen Gruppen in die Matrix, auch wenn ihre Grenzen anders verlaufen. Markiere pro Gruppe „in dieser Aufteilung“, „bereits extern“ oder „bewusst am Szeneneinstieg“ und begründe die Zuordnung. So wird am Ende erkennbar, ob die Aufteilung wirklich fertig ist.

## Phase B · Das bestehende Verhalten charakterisieren

Wähle je betroffener Grenze einen gezielten Referenzfall **vor** der ersten Änderung. Nutze vorhandene Verifier, sofern sie den produktiven Weg über die Szene oder die echte öffentliche Schnittstelle prüfen. Sichere relevante Beobachtungen wie IDs, Reihenfolge der Quittungen, Anzahl verarbeiteter Befehle, Zustand vor und nach Restore und erlaubte nächste Aktion. Quelltextvergleiche belegen die Verdrahtung nur eingeschränkt.

- **Einzelspieler:** Normaler Einstieg in eine Bodenmission, Truppbefehl, mindestens ein Schiff mit Absetzung und Wiedereinstieg, Rückkehr in den normalen Metafluss. Die für die gewählten Gruppen relevanten Varianten erfassen.
- **Mehrspieler:** Lokalhost-ENet mit Host und Client. Prüfe Command → Hostannahme → Teamprojektion → Clientbestätigung → nächster Command. Bei ortsbezogenen Extraktionen zwei aktive Orte, getrennte Sicht, lokale Auswahl und Ortsabbau einbeziehen.
- **Spielstand:** Ein isolierter, aktuell unterstützter Speicherfall, echter Datei-Continue mit frischer Szene und ein kompatibler Altstand. Für Transport den aktuellen Sitz und die Wahl für die nächste Absetzung unterscheiden. Bei einem absichtlich ungültigen Kandidaten muss der bisherige Livezustand gültig bleiben.
- **Laufzeit:** Für betroffene periodische Pfade Zähler oder Profile für Ticks, Signalverarbeitung und Snapshotaufbau mit derselben Referenzszene erfassen. Vermerke bestehende Fehler mit Commit und Reproduktion. Ein vorher roter Fall kann die Abnahme der betroffenen Strecke nicht belegen.

## Phase C · In fachlich vollständigen Schritten herauslösen

1. **Einen zusammenhängenden Vorgang wählen.** Für den Einstieg eignet sich eine Gruppe mit wenigen externen Schreibern und gut belegtem Verhalten. Lege einen Integrationscommit pro rücknehmbarer Zustandsgruppe oder Teilgrenze fest. Bei den ersten Schritten ist eine kompatible delegierende Controllermethode meist günstiger, als sämtliche Aufrufer gleichzeitig umzuziehen.
2. **Eigentümer und Vertrag festlegen.** Gameplay-Mutationen über `SimulationRoot` bzw. den dafür vorgesehenen Runtime-Owner. Registries dienen dem Lookup. EventRouter-Signale veröffentlichen bestätigte Änderungen. Lokale Clientquittungen gehören zu einem sitzungs-/ortsgebundenen Clientablauf, Auswahl und Feedback in die Präsentation. Eine allgemeine Regel für alle Dictionaries genügt hier nicht: Begründe den Owner am konkreten Lebenszyklus.
3. **Eine Quelle übernehmen.** Verschiebe Initialisierung, Änderung, Reset und Lebensende zusammen. Verändere Aufrufer auf ein enges Command-/Lese-API. Falls Aufrufer während der Migration ihren alten Einstieg brauchen, delegiert dieser an denselben Owner. Direkte Fremdzugriffe auf verschobene private Felder durch den echten Vertrag ersetzen. Unterlasse reine Dateiteilung, bei der neue Helfer unverändert per `controller.get/set` den gesamten Controller steuern.
4. **Draht- und Speicherverträge erhalten.** Interne Besitzwechsel erfordern oft keine äußere Formatänderung. Bewahre öffentliche Rückgaben, optionale Feldbedeutung und Altstand-Defaults. RPC-Nodepfade sind Teil der Verbindung. Ist eine Formatänderung wirklich notwendig, beschreibe die Migration, die alten Eingaben und den Abnahmetest im selben Schritt. Stelle einen Restore-Kandidaten erst nach erfolgreicher Gesamtprüfung live.
5. **Lifecycle bereinigen.** Stelle sicher, dass der neue Owner bei Szenenwechseln genau einmal eingerichtet und abgebaut wird. Alte Signale, Timer, Pending-Commands oder asynchrone Ergebnisse dürfen keine neue Ortsinstanz treffen. Vermeide zusätzliche pro-Frame-Pollingrunden, SceneTree-Suchen sowie tiefe Kopien in heißen Pfaden.
6. **Prüfen und integrieren.** Führe den gezielten Verhaltenstest durch. Prüfe danach den jeweils angrenzenden Spielpfad. Dokumentiere die übertragenen Felder und alle verbleibenden alten Aufrufer, bevor die nächste Gruppe startet. Prüfe die Commitreihe erneut im integrierten Stand, sobald eine zwischenzeitliche UI- oder Transportänderung sie berührt.

Für den produktiven Skriptpfad unter `scripts/tests/` ist eine bewusste Kompatibilitätsentscheidung nötig. Die fachliche Extraktion kann beginnen, während Szene und öffentliche Methoden ihre bewährten Einstiegspunkte behalten. Entscheide erst mit dem Aufruferinventar, ob der alte Pfad am Schluss als dünner Szenenadapter verbleibt oder im selben dedizierten Task kontrolliert migriert werden kann. Dokumentiere die Entscheidung anhand von Szenen-, Preload-, RPC- und Testreferenzen.

## Nachweis je Extraktion

| Commit / Gruppe | Entfernte Controllerfelder und Schreibzugriffe | Neuer Owner pro Zustand | Verbleibende Controllermethoden und Zweck | Auswirkungen auf Save, Netz und Lifecycle | Test und Ergebnis |
|---|---|---|---|---|---|
| Auszufüllen | Konkrete Symbole und alte Mutationsstellen | Klasse/Pfad, Command, lesbare Projektion | Dünne Delegation, Eingaberouting oder Darstellung | Vertrag beibehalten oder Migration konkret benennen | Einstieg, beobachtete Wirkung, Vergleich |

Bei einem reinen Aufrufumbau ausdrücklich „kein Zustand übertragen“ eintragen. Zähle zu Diagnosezwecken entfernte direkte Feldzugriffe und übrig gebliebene externe Schreiber. Eine gesunkene Zeilenzahl ist eine Zusatzangabe. Ein Getter um ein weiterhin doppelt gepflegtes Dictionary erfüllt die Abnahme nicht.

## Abnahme des gesamten Tasks

- Jede in Phase A für die Aufteilung ausgewählte Gruppe besitzt den begründeten Ziel-Owner. Das zugehörige alte Controllerfeld und konkurrierende Mutationswege sind entfernt. Für verbleibenden Zustand am Szeneneinstieg stehen Zweck und Lebenszeit in der Matrix.
- Der Spielpfad über Meta-Layer und produktive Missionsszene ist lauffähig. Die betroffenen Einzelspieler-, ENet- und Continue-Fälle wurden auf demselben Integrationskandidaten verifiziert. UI- und Tooltiptexte allein gelten nicht als Nachweis eines bestätigten Zustands.
- Ein normaler Folgebefehl nach einem Ortswechsel, einer Hostquittung und einem Continue funktioniert in den jeweils betroffenen Fällen. Es gibt keine doppelte Reaktion nach dem zweiten Szenenaufbau. Isolierte Nutzerprofile und vergleichbare Lastbedingungen sind dokumentiert.
- Für relevante Hotpaths fehlen zusätzliche Vollscans und Vollkopien; Messwert oder begründeter Prüfbeleg liegt vor. Änderungen an Save- und Netzwerkformaten sind nachvollziehbar und mit den unterstützten älteren Eingaben geprüft.
- Aktualisiere den betroffenen Architektur-/Runtime-Contract knapp um die **tatsächlichen** Owner und Schnittstellen. Der Abschluss nennt Basis- und End-Commit, fachliche Übernahmen, bestätigte Spielpfade, bewusst am Controller verbliebene Zuständigkeiten sowie offene Punkte. Eine nur abgeschlossene Inventur als Planungsstand ausweisen. Die Durchführung ist erst mit den integrierten Extraktionen und deren Abnahme abgeschlossen.

---

## Durchführung · Phase A Arbeitsmatrix (Stand 30.11.2026, Basis `3513a922b`)

**Basisabgleich.** Reviewfixes integriert (main `3513a922b`): N2 (Anflugstil/-pfad/Ankunft im Snapshot, Quittung im Dedupe-Zweig) – Host bleibt Owner, Clientquittung bleibt im Controller → Gruppe G1. S1 (Turmschützensitz) liegt bereits bei `BasePersonnelRuntime` → „bereits extern“. S2 (`_pilot_stays_aboard_by_craft`) liegt noch im Controller, nur im Transport-Checkpoint gesichert → Gruppe G2. Keine fremde offene Controlleränderung in aktiven Worktrees bekannt; die Oberflächenarbeit eines parallelen Chats (`task/ui-toene-werkbank-20261130`) berührt den Controller nicht.

**Maschinelles Inventar.** Controller 41.105 Zeilen, 311 Felder, 467 Konstanten, 1.900 Funktionen, 3 Signale. 112 Felder werden außerhalb des Controllers per Name angesprochen (fast ausschließlich Verifier per `get/set`, dazu `transport_checkpoint.gd`, `stable_mission_lifecycle_checkpoint.gd`). Inventarliste mit Zählung: intern/extern je Feld (Sitzungsnotiz, aus `git grep` erzeugt).

| Gruppe | Felder (Auszug, Zeile) | Semantik / Lebenszeit | Zuordnung | Begründung / Ziel-Owner |
|---|---|---|---|---|
| G1 Client-Netzquittungen | `_pending_network_dropship_commands_by_craft`, `_network_dropship_feedback_by_craft`, `_pending_network_fireteam_commands`, `_network_fireteam_command_feedback`, Sequenzen, Zähler (590–599) | kurzlebiger Clientablauf je Schiff/Trupp, Szene/Session | **in dieser Aufteilung (E1)** | Host bleibt Owner der Karte; die ausstehende Quittung ist eigener Ablaufzustand → eigener Clientablauf-Owner unter `scripts/mission/` |
| G2 Entscheidung nächste Absetzung | `_pilot_stays_aboard_by_craft` (713) | pro Schiff, Einsatz, über Continue | **in dieser Aufteilung (E2)** | Kern des Transport-Owners; getrennt von aktueller Besatzung |
| G3 Stationsshuttle-Belege | `_station_craft_requests`, `_station_handoff_requests`, `_station_shuttle_*` (40654–40663) | Belege je Shuttleauftrag, Szene | **in dieser Aufteilung (E3)** | geschlossener Block ohne externe Feldzugriffe |
| G4 Transportbesatzung und Präsenz | `_embarked_unit_ids`, `_deployed_unit_ids`, `_deployed_unit_positions`, `_runtime_activation_pending_fireteam_ids`, `_post_drop_security_pending_fireteam_ids`, `_field_landing_by_craft`, `_selected_team_boarding_requests`, `_campaign_extraction_craft_id` (714–718, 40011, 40356, 39784) | Gameplay-Wahrheit pro Person/Schiff, Checkpoint | in dieser Aufteilung, **Folgeschritt nach E2** | Ziel: derselbe Transport-Owner wie G2; 120+ externe Testzugriffe → Kompatibilitäts-Properties nötig |
| G5 Absetzfolge | `_drop_sequence_*` (683–708), `_parallel_drop_sequences_by_craft` (709) | Ablauf je Schiff | in dieser Aufteilung, Folgeschritt | gehört zum Transport-Owner; `transport_checkpoint.publish` setzt per String |
| G6 Missionsschiff-Karte/Anzeige | `_mission_drop_*`, `_drop_ship_*`, `_lz_*` | ausgewähltes Schiff, Karten und Checkpoint | verlagert | `MissionDropshipCardsState`: Karten und nächster Flug; laufende Absetzfolge wird projiziert |
| G7 Anflugentscheidung | `_current_approach_index/style/path`, `_current_arrival_mode` | nächster Flugbefehl | mit G6 verlagert | laufender Flug bleibt in der Karte sichtbar |
| G8 Kampagnen-Rückzug/Abflug | `_campaign_departure_gate`, `_retreat_armed_*`, `_polisa_service_return_gate`, `_return_step_refusal`, `_campaign_extraction_*` (15431–15634, 39784–39786) | Szene | G8 verlagert | eigener Lebenszyklus mit Metafluss |
| G9 Direkte Einzelbefehle | `_detached_units`, `_pending_direct_moves`, `_direct_*` | Szene | verlagert | `MissionDirectUnitOrders`; `_selected_unit_id` bleibt Eingabe am Controller |
| G10 Befehlspläne | `_order_plans_by_key`, `_area_orders_by_id`, `_multi_fireteam_plans_by_id`, Sequenzen (741–746) | pro Trupp, Szene | verlagert | taktischer Plan-Owner (`scripts/tactical/`) |
| G11 Ausführungszustand Trupps | `_phase_execution_by_fireteam`, `_ad_hoc_*`, `_area_*_execution_by_fireteam`, `_suppression_*` (769–784) | pro Trupp | verlagert | teils bereits Controller-Objekte (`_ad_hoc_order_controller`, `_tactical_stance_controller`) |
| G12 Auswahl und Eingabegesten | `_selected_fireteam_ids`, `_focused_fireteam_id`, `_selection_*`, `_right_order_*`, `_area_order_press/drag_*`, `_dragged_waypoint_*` (526–528, 735–767) | lokal, kurzlebig | **bewusst am Szeneneinstieg** | Präsentation/Eingabe; keine Gameplay-Wahrheit |
| G13 HUD-Projektion, Delta-Rendering, Taktung | `_periodic_hud_*`, `_mission_hud_*`, `_last_*_signature`, `_card_refresh_*` (541–571, 648–660) | Darstellung | bewusst am Szeneneinstieg (ggf. eigener Presenter-Task) | abgeleitete Daten |
| G14 Funk, Sprechblasen, Ereignislog | `_funk_*`, `_npc_thought_*`, `_fireteamleader_feedback_*`, `_tactical_event_log` (532–585) | Darstellung | bewusst am Szeneneinstieg | Präsentation |
| G15 Diagnose/Messung | `_*_timing_debug_*`, `_release_*` (603–614, 667–682) | Diagnose | bewusst am Szeneneinstieg | keine Spielwahrheit |
| G16 Szenenverdrahtung | `@export` NodePaths, `preview_mode`, Bridges/Adapter-Referenzen (493–518) | Szene | bewusst am Szeneneinstieg | Szeneneinstieg |
| G17 Luftlage | `_air_asset_*`, `_air_radar_projection_*`, `_air_defense_feedback_text` | Projektion | Folgeschritt (prüfen) | Lesedaten aus SimulationRoot |
| G18 Abgeleitete Caches | `_hex_ship_footprint_*`, `_map_world_bounds_cache*`, `_campaign_ground_access_cache` | abgeleitet | bewusst am Szeneneinstieg | Caches, keine Wahrheit |
| Turmschützensitz | (HomebaseScreen, nicht Controller) | Basis | **bereits extern** (RF-S1) | `BasePersonnelRuntime` |

**Pfadentscheidung `scripts/tests/`.** Die Szene `scenes/tests/mission_reactivity_test.tscn`, `meta_layer_flow.gd`, die Checkpoints (`transport_checkpoint.gd`, `stable_mission_lifecycle_checkpoint.gd`) und über hundert Verifier referenzieren Pfad, Methoden und Feldnamen. Der Controllerpfad bleibt in dieser Runde als Szeneneinstieg bestehen. Neue Owner liegen unter `scripts/mission/`. Ob der Pfad am Ende als dünner Adapter bleibt, wird nach G4–G6 entschieden.

**Reihenfolge.** E1 (G1) → E2 (G2, Transport-Owner anlegen) → E3 (G3) → Folgeschritte G4/G5/G6 in den Transport-Owner → G7 → G8–G11.

## Durchführung · Runde 1 (E1–E3), 30.11./01.12.2026

**Team.** Integrator Opus (Hauptsitzung, Schreibhoheit Controller). Subagent „Zustandsbesitz und Umsetzung“ (Opus, Standard-Reasoning): Belege G1–G3 (`MISSIONSCONTROLLER_AUFTEILUNG_BESITZBELEGE_2026_11_30.md`), danach die drei Owner-Dateien und `mca_owner_units_verifier`. Subagent „Verhalten und Kompatibilität“ (Sonnet, Standard-Reasoning): Referenzläufe vorher/nachher, `mca_g1/g2/g3`-Verifier, Bericht `MISSIONSCONTROLLER_AUFTEILUNG_VERHALTEN_2026_11_30.md`. Baseline lief in einem eigenen Worktree auf main `3513a922b`, Nachher im Aufteilungs-Worktree; alle Godot-Läufe seriell mit isoliertem Profil.

**Ownerentscheidungen.** Alle drei Gruppen sind kurzlebiger bzw. ortsgebundener Ablaufzustand ohne eigene Gameplay-Mutation; deshalb kein Umweg über `SimulationRoot`, sondern je ein `RefCounted`-Owner unter `scripts/mission/`, den der Controller genau einmal je Instanz erzeugt (Lebenszeit = Controller-/Ortsinstanz; Orte bleiben beim Wiederbesuch resident, Datei-Continue baut neu). Die Owner kennen weder Controller noch Nodes; Prüfungen fremden Zustands (Actor, Hex, Visit, Karte) und alle Transportmutationen bleiben am Controller.

| Commit / Gruppe | Entfernte Controllerfelder und Schreibzugriffe | Neuer Owner pro Zustand | Verbleibende Controllermethoden und Zweck | Save, Netz, Lifecycle | Test und Ergebnis (vorher → nachher) |
|---|---|---|---|---|---|
| E1 Client-Netzquittungen | 8 Felder: `_network_dropship_command_sequence`, `_network_fireteam_command_sequence`, `_pending_network_fireteam_commands`, `_network_fireteam_command_feedback`, `_pending_network_dropship_commands_by_craft`, `_network_dropship_feedback_by_craft`, `_network_dropship_pending_timeout_count`, `_network_dropship_pending_blocked_submit_count`; Schreiber in Senden, Hostresultat, Snapshot-Dedupe, Frame-Abbau | `scripts/mission/mission_network_command_receipts.gd` (`begin_*`, `apply_*_result`, `apply_dropship_cards`, `advance`, Lesen `is_*_pending`, `get_dropship_*`, `debug_snapshot`; statisch `card_satisfies_pending`, `action_label`, `reason_label`, `sanitize_approach_angle_name`) | Senden über SimulationRoot, Verteilung nach `source_context`, `_last_command_text`/`_update_ui`; alle bisherigen Methoden als dünne Delegation; zwei Kompatibilitäts-Properties (Speicher im Owner) für Altverifier | kein Save; Drahtformat und command_id-Form unverändert; schneller Ausstieg in `advance` bei leeren Dicts | `mca_g1` (zwei ENet-Peers) 39/0 → 39/0; `flight_command_ack_enet` 39/0 → 39/0; `task_1114` 13/0, `task_1155` 17/0, `review_20261102_p2` 27/0 unverändert; `mca_owner_units` 48/0 |
| E2 Nächste-Absetzung-Wahl | `_pilot_stays_aboard_by_craft` als gespeichertes Feld; Schreiber `request_campaign_pilot_disembark_toggle` | `scripts/mission/transport_next_drop_choice.gd` (`toggle`, `set_choice`, `stays_aboard`, `disembark_selected`, `replace_all`, `export_all`, `forget`, `reset`) | Toggle-Command mit Kartenprüfung, `_is_pilot_kept_aboard`, `_is_pilot_disembark_selected`; Feldname als Property (get = Kopie, set = gefiltertes Ersetzen) | Checkpointfeld `fields._pilot_stays_aboard_by_craft` unverändert (Altstand ohne Feld = Standard); nicht repliziert wie bisher | `mca_g2` 21/0 → 21/0; `transport_pilot_choice_20261130` 24/0, `pilot_stays_aboard_20261127` 61/0, `pilot_choice_continue_20261130` (Datei-Continue) 66/0 unverändert |
| E3 Stationsshuttle-Belege | 10 Felder `_station_craft_requests`, `_station_handoff_requests`, `_station_shuttle_*` (Abflug, Ankunft, Ausmusterung, Heimkehr, Storno, drei Pending) | `scripts/mission/polisa_station_service_ledger.gd` (`lookup_request`/`store_request`, `put/get/has_receipt`, `get_arrival`, `get/set/clear_pending`, `reset`, `debug_snapshot`; `controller_id` = Instanz-ID des Controllers) | alle öffentlichen `record_*`/`verify_*`/`retire_*`/`admit_station_craft`/`commit_station_crew_handoff` unverändert; Feldnamen entfallen ganz | kein Save (wie bisher); Belegform bitgleich; Bindung an die Controllerinstanz bleibt | `mca_g3` 30/0 → 30/0; `polisa_shuttle_real_ground` 16/0, `polisa_recruit_controller` und `polisa_shuttle_dispatcher` PASS unverändert |

Zusätzlich delegieren die bisher doppelten reinen Helfer `_build_dropship_command_action_label`, `_build_network_mission_interaction_reason_label` und `_sanitize_approach_angle_name` an die statischen Funktionen des E1-Owners (wörtlich verglichen). Controller 41.105 → 40.968 Zeilen (Zusatzangabe). Entfernte direkte Fremdzugriffe: 0 auf G3; G1/G2 bleiben für 6 Altverifier und den Transport-Checkpoint über die Properties lesbar.

**Vorbestehend rot (vorher = nachher, nicht durch diese Runde):** `task_1113` 10/6 und `task_1116` 10/6 (Fixture ohne Laufzeitkontext; derselbe Pfad ist in `flight_command_ack_enet`/`mca_g1` grün), `polisa_shuttle_full_loop_verifier` 16/2, `polisa_real_roundtrip_verifier` 12/1.

**Befunde für Folgeschritte (Verhalten bewusst unverändert):**
- Ausstehende Truppbefehle haben keinen Timeout; ohne Hostantwort bleibt GO für den Trupp bis Szenenende gesperrt (Dropship: 8 s). Jetzt an einer Stelle behebbar (`MissionNetworkCommandReceipts.advance`).
- Die Pilotenwahl gilt je Schiff dauerhaft, nicht nur für die nächste Absetzung, und läuft nicht übers Netz; Eintrag wird beim Ausmustern eines Schiffs nicht entfernt (`forget` steht bereit).
- Stationsbelege werden nie gelöscht und sind nicht gespeichert; eine neue Controllerinstanz erkennt alte Belege absichtlich nicht.
- `_network_mission_interaction_feedback` hat zwei Schreiber (Quittung und Fortschrittsanzeige aus dem Host-Snapshot); vor einer Extraktion erst trennen.
- Robocopy des Importcaches braucht `/XJ`: `.godot\review7_original_main_…\.godot` ist eine Junction zurück auf `.godot` (Endlosschleife beim Kopieren).

**Stand der Gesamtabnahme.** Runde 1 ist integriert und belegt. Die Aufteilung insgesamt ist **nicht** abgeschlossen: G4–G6 (Transportbesatzung, Absetzfolge, Missionsschiff-Karten) in den Transport-Owner, danach G7–G11, stehen laut Matrix aus. Ein ENet-Lauf mit zwei aktiven Orten wurde in dieser Runde nicht gebraucht (keine ortsübergreifende Gruppe betroffen).

## Durchführung · Runde 2, Teilgrenze R2a (Transportbesatzung und Präsenz), 01.12.2026

**Team.** Integrator Opus wendet die Controllerseite an. Subagent „Zustandsbesitz“ (Opus) liefert Belege (`MISSIONSCONTROLLER_AUFTEILUNG_BESITZBELEGE_R2_2026_12_01.md`), den Owner, den Owner-Test `mca_r2a_transport_state_units_verifier` und eine verankerte Umstellliste (`…_R2A_PATCHPLAN_2026_12_01.md/.json`, 48 Einträge: 5 Deklarationen, 42 Schreiber, 1 Hotpath; jeder alte Snippet kam genau einmal vor). Subagent „Verhalten“ (Sonnet) fährt Baseline und Nachher auf demselben Worktree (vor bzw. nach der Anwendung) und schreibt `mca_r2a_transport_presence_verifier` (`…_VERHALTEN_R2_2026_12_01.md`).

**Wahrheit und Ownerentscheidung.** Die bestätigte physische Präsenz (Actor-Meta `dropship_embarked`, Sichtbarkeit, Hex-Zustand) setzt `SimulationRoot` beim Commit der Effekte `dropship_embark_unit`/`dropship_deploy_unit`. Die Controllerdicts waren die **Transportplanung** (wer gehört zu welchem Schiff, wohin abgesetzt) und werden schon beim Einreihen geschrieben; bis zum Commit weichen sie bewusst ab (`transport_checkpoint.stable()` verweigert in diesem Fenster). Neuer Owner `scripts/mission/mission_transport_state.gd` ist deshalb reiner Planungs-Owner: keine Meta, keine Effekte, gleiche Dict-Form, Ersetzen ohne Kopie, kein automatischer Reset (wie bisher; residente Orte tragen ihren Stand). `TransportNextDropChoice` (E2) ist als Member `next_drop_choice` komponiert.

| Commit / Gruppe | Entfernte Controllerfelder und Schreibzugriffe | Neuer Owner pro Zustand | Verbleibende Controllermethoden und Zweck | Save, Netz, Lifecycle | Test und Ergebnis (vorher → nachher) |
|---|---|---|---|---|---|
| R2a Transportpräsenz | Speicher von `_embarked_unit_ids`, `_deployed_unit_ids`, `_deployed_unit_positions`, `_runtime_activation_pending_fireteam_ids`, `_post_drop_security_pending_fireteam_ids`, `_field_landing_by_craft`, `_selected_team_boarding_requests`, `_campaign_extraction_craft_id/_poll/_elapsed`; 42 Schreibstellen in ~20 Methoden auf Commands umgestellt (Einsteigen, Absetzen, Bodenregistrierung, Position, Entfernen, Ersetzen aus Planung/Meta-Delta/Host-Snapshot/Kartenwechsel, Truppflags, Landungen, Einstiegs- und Extraktionstakt). Keine direkte Schreibstelle mehr im Controller. | `MissionTransportState`: `mark_embarked`, `note_embarked`, `mark_deployed`, `register_ground`, `set_deployed_position`, `forget_unit/_embarked/_deployed`, `replace_presence` (null = unverändert), `rebuild_embarked_from_payload`, `prune_positions`, Truppflags, `set/forget/get_landing`, `begin/advance/end_team_boarding`, `begin/advance/end_extraction`; Lesen `is_embarked`, `is_deployed`, `get_position`, sortierte Listen | Orchestrierung mit Actor-/SimulationRoot-Zugriffen (Einstiegsprüfung, Bewegung, Texte, Effekte einreihen); zehn Referenz-Properties (Getter = Owner-Dict, Setter = Ersetzen) für Checkpoint und ~56 Altverifier, davon 12 Stellen mit Index-Mutation am geholten Dict | Transport-Checkpoint unverändert (FIELDS, Typprüfung, `publish` über Setter ohne Kopie); Host-Snapshot ersetzt nur deployed/embarked, Positionen bleiben; Hotpath `_apply_drop_presence_state_to_units` holt Referenz einmal lokal | `mca_r2a_transport_presence` 26/0 → 26/0; `transport_checkpoint` 66/0 → 66/0; `campaign_active_mission_continue` (Datei-Continue) 89/0 → 89/0; `pilot_aboard_save_20261128` 53/0 → 53/0; `campaign_casualty_player_boarding` 247/0 → 247/0; `compact_team_actual_boarding` 98/0 → 98/0; `air_arrival_circle` 166/0 → 166/0; `hex_base_boarding` 65/0 → 65/0; `campaign_mission_handoff_test` exit 0 → exit 0; ENet `flight_command_ack_enet` 39/0 und `mca_g1` 39/0 unverändert; nur nachher: Owner-Test 34/0, `location_resource_runtime` 21/0, `polisa_real_visit_board_retire_probe` 37/0, `polisa_recruit_controller` PASS, `campaign_respawn_pickup_recruit` 91/4 → 91/4 (vorbestehend: viermal „die ganze Besatzung steigt aus“, wie `polisa_real_roundtrip` 12/1) |

**Vorbestehend und Lücken.** `task_1115` (ENet Deboard/Return, Clientpräsenz) war vorher 8/17 und ist nachher identisch rot, mit denselben 17 Meldungen. Ein grüner ENet-Absetzlauf mit Host und Client fehlt deshalb. Die Clientkonvergenz ist über `apply_authoritative_mission_dropship_snapshot` (`mca_r2a`) und die ENet-Quittungsläufe abgedeckt. `polisa_real_visit_board_retire_probe` meldet zweimal `Nonexistent 'bool' constructor` in `bool(unit.get("is_fireteam_lead"))` (Controller, unverändert seit vor R2a), und zwar wenn `get` null liefert. Der Fehler ist vorbestehend, der Lauf bleibt grün. `campaign_respawn_pickup_recruit` verlangt `SB_REVIEW2_USER_DIR` im Wegwerfprofil.

**Folgeschritt.** R2b Absetzfolge (`_drop_sequence_*`, `_parallel_drop_sequences_by_craft`, ~101 Schreibstellen), danach R2c Missionsschiff-Karten/LZ (~150 Schreibstellen).

## Durchführung · Runde 2, Teilgrenze R2b (Absetzfolge), 01.12.2026

**Ownerentscheidung.** Eigener Owner `scripts/mission/mission_drop_sequence_state.gd` (`MissionDropSequenceState`), nicht Teil von `MissionTransportState`: Die Planung lebt über alle Sequenzen und wird nie automatisch zurückgesetzt; eine Sequenz lebt von `start`/`begin_unloading` bis `clear` und wird parallel geparkt und übernommen. Sie ist zudem der einzige Teil, der pro Tick rechnet. Die aktive Sequenz liegt als typisierte Einzelfelder im Owner, parallele Sequenzen als Dicts je Schiff; `capture()` liefert exakt die bisherige Checkpointform (Belege: `MISSIONSCONTROLLER_AUFTEILUNG_BESITZBELEGE_R2B_2026_12_01.md`, Plan: `…_R2B_PATCHPLAN_2026_12_01.md/.json`, 44 Einträge).

**Hotpath-Form (bewusster Kompromiss).** Statt 1:1-Properties (statisch 195 Getter-Aufrufstellen im Tickpfad) holen 20 Tickfunktionen einmal eine typisierte Referenz (`var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq`); danach 0 Property-Getter im Tickpfad. Zustandswechsel (Start, Phase, Einheit abgesetzt, Hex-Fortschritt, Parken/Übernehmen, Abschluss, Kreisen abgelehnt) laufen über Commands. Die reine Integration von `position` (`move_toward`), `timer` (`+=`/`-=`) und `last_presented` schreibt die Tickrechnung des Controllers weiter direkt über diese Referenz. Das ist Rechenarbeit am Owner-Zustand innerhalb eines Ticks, keine zweite Quelle.

| Commit / Gruppe | Entfernte Controllerfelder und Schreibzugriffe | Neuer Owner pro Zustand | Verbleibende Controllermethoden und Zweck | Save, Netz, Lifecycle | Test und Ergebnis (vorher → nachher) |
|---|---|---|---|---|---|
| R2b Absetzfolge | Speicher von 21 `_drop_sequence_*`-Feldern und `_parallel_drop_sequences_by_craft`; alle Schreiber auf Commands bzw. Tickrechnung über `_drop_seq` (Prüfung mit `\b`-verankertem Muster: keine direkte Feldschreibung mehr) | `MissionDropSequenceState`: `prepare`, `start`, `begin_unloading`, `set_phase`, `set_position`, `refuse_circle`, `advance_unit_index`, `apply_hex_progress`, `add/remove_embarked`, `add/remove/set_units`, `mark_tick_start/_end`, `clear`, `set/forget/replace_parallel`, `set_parallel_field`, `add/remove_parallel_embarked`; Lesen `is_active`, `is_active_for_craft`, `capture`, `has/get_parallel` | Tickorchestrierung (Bewegung, Hex-Aufnahme über SimulationRoot, Effekte, Karten), `_capture_active_drop_sequence`/`_is_drop_sequence_active` als Delegation; 22 Properties (PAR mit Referenz-Getter für 12 Index-Mutationen in Polisa-Tests); `meta_layer_flow` ruft weiter `_complete_drop_sequence_deployment`/`_advance_primary_drop_sequence_unloading` | Checkpointform unverändert (`publish` setzt weiter per `owner.set("_drop_sequence_"+key)` über die Properties); keine neuen Kopien; Perf `_update_drop_sequence` mit 8 geparkten Schiffen 3661 → ~2500 µs (zwei Nachher-Läufe, ein Vorher-Lauf; Hinweis, kein Beleg) | `mca_r2b_drop_sequence` 20/0 → 20/0; `transport_checkpoint` 66/0; `mca_r2a` 26/0; `mca_g3` 30/0; `polisa_shuttle_real_ground` 16/0; `air_crash_rules` 51/0; `air_shootdown` exit 0; `air_defense_approach_landing` 26/0; `mission_drop_refusal_message` (echte Szene) 121/0; `playtest_20261109_actual_craft_return_binding` 19/0; `pilot_aboard_save_20261128` 53/0; `air_arrival_circle` 166/0; Datei-Continue 89/0 – alle unverändert; nur nachher Owner-Tests 28/0 und 34/0, `polisa_real_visit_board_retire_probe` 37/0, `polisa_recruit_controller` PASS |

**Vorbestehend rot (gleich vorher/nachher):** `hex_admission_slots` 68/1 (`invalid H8 ramp cannot be an admission anchor`), `bugfix_mission_multi_dropship_cards` 41/20 (zweites Schiff startet in `mission_reactivity_test` nicht: „Landeplatz ist noch nicht bereit“, `_prepare_ground_ship_landing`), `polisa_shuttle_full_loop` 16/2.

**Befunde / Lücken.** (1) `_update_drop_sequence` wächst überlinear mit geparkten Sequenzen (4 → 8: ×3,3; 8 geparkt ≈ 2,5 ms je Tick) – vorbestehend, Ursache nicht die Zugriffsform; Folgepunkt. (2) Zwei Schiffe lassen sich in der echten Testszene nicht starten (siehe oben); Mehrschiffpfade sind über Fixture- und Kampagnenläufe abgedeckt. (3) Kein grüner ENet-Lauf für die Clientsicht der Absetzfolge (`task_1115` vorbestehend 8/17). (4) Der Checkpoint setzt die aktive Sequenz weiter dynamisch per Namen; eine explizite Einlese-Methode am Owner wäre auffindbarer (Folgepunkt, kein Formatwechsel).

## Durchführung · Runde 2, Teilgrenze R2c (Missionsschiff-Karten), 01.12.2026 – bewusst nicht verlagert

**Befund (Belege `MISSIONSCONTROLLER_AUFTEILUNG_BESITZBELEGE_R2C_2026_12_01.md`):**
- Die Einzelfelder `_mission_drop_*`, `_current_approach_*` und `_current_arrival_mode` sind keine abgeleitete Projektion der Karte. Sie bilden eine **bidirektionale Arbeitskopie** der Karte des ausgewählten Schiffs:
  - Die Karte wird beim Auswahlwechsel, beim Host-Snapshot und bei der Planung in die Felder geladen.
  - Die Felder werden über `_store_selected_mission_dropship_plan` zurückgeschrieben. 21 von 45 Schreibern verlassen sich auf dieses spätere Zurückschreiben.
  - `get_planning_state` hat Nebenwirkungen.
  - `commit_station_crew_handoff` schreibt beide Seiten.
- Eine 1:1-Verlagerung hätte einen Datenbehälter mit 26 öffentlichen Feldern und 160 freien Controller-Schreibstellen ergeben. Das wäre eine Doppelhaltung ohne geklärten Besitz und verfehlt die Abnahme. Der vorbereitete Owner und der Patchplan (142 Einträge) wurden deshalb verworfen und **nicht** ins Repository übernommen.

**Spielfehler bestätigt (vorbestehend, Stand `607769922` = main für diesen Pfad):**
- Die im Einsatz gewählten Werte für Anflugstil, Anflugart und Ankunft gehen beim Datei-Continue verloren. Nach dem Laden stehen Karte, Einzelfelder und Flow-Planungsstand wieder auf normal / normal / land.
- Ursache:
  - Die Einzelfelder stehen nicht in `transport_checkpoint.FIELDS`.
  - Danach schreibt `get_planning_state` (über `campaign_active_world_transaction.gd:94`) ihre Standardwerte in die Karte.
- Reproduktion: `scripts/tests/mca_r2c_approach_continue_probe.gd` (Ausgabe `PROBE_RESULT=BESTAETIGT_KARTE_NACH_CONTINUE_VERLOREN`).
- Kartenverhalten auf dem Ausgangsstand: `scripts/tests/mca_r2c_dropship_cards_verifier.gd` 42/0. Er meldet `export_changes_after_get_planning_state=true`.

**Folgetask:** `docs/tasks/MISSIONSSCHIFF_KARTEN_ARBEITSKOPIE_2026_12_01.md`
- Schritt A: Fix der Anflugwahl über Continue.
- Schritt B: Arbeitskopie auflösen, Karte als einzige Quelle, Auswahl getrennt.
- Erst danach wird G6 verlagert.

## Stand nach Runde 2 (01.12.2026)

- **Verlagert und belegt:**
  - G1–G3 (Runde 1): Client-Quittungen, Pilotenwahl, Stationsshuttle-Belege.
  - G4 (R2a): Transportpräsenz.
  - G5 (R2b): Absetzfolge.
- **Bewusst offen:** G6 Missionsschiff-Karten, siehe Folgetask, sowie G7–G11 laut Matrix.
- **Bewusst am Szeneneinstieg:** G12–G18 laut Matrix.
- **Commits auf `task/missionscontroller-aufteilung-20261130`:**
  - Basis `3513a922b`
  - `0927262e4` (Runde 1)
  - `94096c922` (R2a)
  - `607769922` (R2b)
  - Abschluss-Doku R2c
- **Nicht in `main` gemergt.**
- **Die Gesamtaufteilung ist nicht abgeschlossen.**

## Zusammenführung mit `main` (01.12.2026)

Merge von `origin/main` (`30420fd89`, 33 Commits, u. a. Block H und G1 S0–S1d aus einer parallelen Controllerarbeit). Textkonflikt nur in `IMPLEMENTATION_STATUS.md`; dort wurden beide Seiten behalten. Semantisch nachgezogen:
- `_on_air_ship_touchdown` (H1, Landung an anderer Stelle) schrieb Absetzfolge und Landeplatz am Owner vorbei. Neu: `MissionDropSequenceState.relocate_ship` und `MissionTransportState.relocate_landing`, gleiche Felder und Werte.
- Die eingefrorene Oberfläche `controller_api_surface.json` (G1 S0, nur anhängen) enthält 16 Felder, die Runde 1 entfernt hatte. Sie stehen jetzt als **nur lesende Weiterleiter** auf `MissionNetworkCommandReceipts`/`PolisaStationServiceLedger` am Controller, ohne eigenen Speicher und ohne Setter.

Nachweise nach dem Merge:
- Grün:
  - `controller_api_surface` 2272/0
  - Owner-Tests 48/0, 34/0, 28/0
  - `mca_r2a` 26/0, `mca_r2b` 20/0, `mca_g1` 39/0, `mca_g2` 21/0, `mca_g3` 30/0
  - `transport_checkpoint` 66/0, `flight_command_ack_enet` 39/0, `mca_r2c` 42/0
  - `air_arrival_circle` 166/0, `mission_ship_flight_h_probe` 82/0, `mission_dropship_reland_probe` 69/0
  - `air_fuel` 183/0, `air_sortie_checkpoint` 249/0
- Rot, aber auf blankem `origin/main` identisch rot, also nicht durch den Merge:
  - `campaign_active_mission_continue` 87/2
  - `mission_drop_refusal_message` 66/2
  - Beide erwarten noch das Hochladen in der Heimatbasis, das seit `950f4c3f5` nur noch in Polisa geht.

## Runde 3: G8 Rückzug und Abflug (01.12.2026)

| Gruppe | Verlagerung und Zustandsbesitz | Verbleib am Controller / Kompatibilität | Vergleich |
|---|---|---|---|
| G8 | `MissionDepartureState` besitzt Gates, Rückfrage je Schiff und Ablehnungstext; Änderungen laufen über Commands. | Karten, Timer, Meldungen und Abflug bleiben; bisherige Felder sind lesende Properties. | API 2272/0, Owner 57/0, Tanker 124/0 und `campaign_casualty_final_fix` bestanden. 56 Prüfer gegen `sum_vorher.txt`: gleiche Zähler außer `mca_g1_client_ack` 32/7 → 39/0; Ursache unklar. Drei vorbestehende Timeouts nicht erneut ausgeführt. Details: `sum_nachher_g8.txt`. |

## Runde 3: G9 Einzelbefehle (02.12.2026)

| Gruppe | Verlagerung und Zustandsbesitz | Verbleib am Controller / Kompatibilität | Vergleich |
|---|---|---|---|
| G9 | `MissionDirectUnitOrders` besitzt abgelöste Personen, laufende Einzelwege, Aktionsprotokoll, Befehlsfolge und Abfragetakt. | Auswahl und Senden an Bewegung/Simulation bleiben am Controller; alte Felder sind lesende Properties. | API 2272/0; 56 Prüfer gegen Vorher gleich außer ACK 32/7 → 39/0; drei Timeouts ausgelassen. Einzelsteuerung 100/101 → 100/101, gleicher vorbestehender Multiplayer-Hinweisfehler; `sum_nachher_g9.txt`. |

## Runde 3: G10 Befehlspläne (02.12.2026)

| Gruppe | Verlagerung und Zustandsbesitz | Verbleib / Kompatibilität | Vergleich |
|---|---|---|---|
| G10 | `MissionOrderPlanStore` besitzt Tabellen und Zähler; Änderungen über Commands. | Planobjekte bleiben veränderliche Referenzen; Properties für Checkpoint und Prüfer. | API 2272/0, Owner 57/0, Lifecycle 27/0, Rechtsklick 21/0, Tick 16/0, Wegpunkt 17/0; Details `sum_nachher_g10.txt`. Vollständige Serie folgt auf Endstand. |

## Runde 3: G11 Truppausführung (02.12.2026)

| Gruppe | Verlagerung und Zustandsbesitz | Verbleib / Kompatibilität | Vergleich |
|---|---|---|---|
| G11 | `FireteamExecutionState` besitzt Ausführungs- und Unterdrückungstabellen; Übergänge über Commands. | Tickorchestrierung und abgeleiteter Regelcache bleiben am Controller; Properties für bestehende Leser. | API 2272/0, Owner 57/0, Tick 16/0, Unterdrückung 203/0, Wegpunkt 17/0, Konflikt 23/0. Gesamtlaufdauer 55 s vorher / 63 s nachher ist kein Hotpath-Profil; separate Laufzeitmessung offen. `sum_nachher_g11.txt`. |

## Runde 3: G6/G7 Schiffskarten und Anflugwahl (02.12.2026)

| Gruppe | Verlagerung und Zustandsbesitz | Verbleib / Kompatibilität | Vergleich |
|---|---|---|---|
| G6/G7 | `MissionDropshipCardsState` besitzt Karten, Auswahl, Identität, Flugstand und nächsten Flug. Commands einschließlich Ausmustern; alte Felder bleiben typisierte Checkpoint-Properties. | Projektion der laufenden Absetzfolge und Ablauf bleiben am Controller; Karte zeigt den laufenden Winkel, Einzelfelder die Wahl für den nächsten Flug. Kartenliste bewahrt Referenzzugriff. | Endstand: API 2272/0, Owner 59/0, Checkpoint 66/0, Karten 43/0, ENet 39/0, Client-ACK 39/0, Anflug-Continue 55/0, Piloten-Continue 66/0; 56 Vergleichsprüfer ohne neue Ergebnisabweichung außer zuvor rotem ACK jetzt grün. Einzelsteuerung 100/101 → 101/101. Drei vorbestehende Timeouts nicht wiederholt; bekannte rote Fälle bleiben rot. `sum_endstand_g6.txt`. |

**Offen:** Export bleibt leseabhängig. Das im Plan vorgeschlagene bloße Ablegen vor Export kann Identitätskonflikte verdecken und Zustand bei abgelehntem Export verändern; der vorgeschlagene sichere Ansatz benötigt gesonderten Task, da `transport_checkpoint.gd` laut Auftrag nur lesend geprüft werden darf. G11-Hotpath ist funktional verglichen, aber nicht separat profiliert. Polisa-Ausmusterungsprobe 37/0 meldet unverändert 11 Scriptfehler.
