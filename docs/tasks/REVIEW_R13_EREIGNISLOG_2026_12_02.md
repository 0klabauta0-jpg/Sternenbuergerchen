# R13: Taktisches Ereignislog revisionsbasiert lesen

Den aktuellen Main-Stand der integrierten Fensterung und den Nachlauf dokumentiert der [Folgetask zur Ereignishistorie](REVIEW_R13_EREIGNISFENSTER_2026_12_02.md). Die folgenden Befunde beschreiben frühere Teilschritte.

## Ziel und Ursache
Das HUD fragt regelmaessig Meldungen ab. `TacticalEventLog.get_snapshot` kopiert und sortiert zuvor jedes Ereignis vollstaendig, auch bei begrenzter Ausgabe und unveraendertem Log. Der Besitzer haelt die Ereignisse bereits sortiert.

## Umfang und Nichtziele
Besitzerrevision und geordnete begrenzte Abfrage einfuehren; HUD-Darstellung soll unveraendertes Log nicht erneut voll kopieren. Keine neue Gameplaywahrheit; kein Verlust der Filter-, Deduplizier-, Scroll- oder Kontaktanzeige.

## Grundlagen
Arbeitsplan 02.12.2026 Paket 7/R13; `scripts/tactical/tactical_event_log.gd`, `scripts/ui/tactical_event_log_panel.gd`, `scripts/ui/mission_shell_hud.gd`, `docs/ARCHITECTURE.md`.

## Akzeptanz
Stilles HUD, Bursts und Gleichstand von Zeitstempeln: gleiche Ordnung und sichtbare Inhalte, keine Vollkopie ohne Ereignisaenderung. Begrenzte Abfragen kopieren nur angeforderte Eintraege. Rueckgaben duerfen die Daten des Besitzers nicht aendern; Selektion, Kontakt-Deduplizierung, scrollbare Historie und Meldungstimer bleiben korrekt.

## Betroffene Dateien und Pruefung
Ereignislog-Owner und betroffene HUD-Anbindungen; vorhandene Eventlog- und O10-Pruefer sowie gezielter Verifier mit Wegwerfprofil. Performancevergleich nur ohne konkurrierende Prozesse.

## Risiken
Kontaktmeldungen werden vor der Anzeige gruppiert, Auswahlfilter und nicht begrenzte Historie brauchen weiterhin Zugriff auf aeltere Eintraege. Zuerst Datenzugriff absichern, danach jede verbleibende Vollkopie im tatsaechlichen Panelpfad pruefen; unvollstaendige Schritte nicht als Paketabnahme melden.

## Teilkandidat: Owner und Toast-HUD
- `TacticalEventLog` fuehrt eine monoton steigende Revision bei neuen Ereignissen, Kuerzung und nichtleerem Reset. Bereits beim Schreiben sortierte Eintraege werden beim Lesen nicht erneut vollstaendig kopiert und sortiert. Bei begrenzter Ausgabe werden nur die angeforderten Dictionaries tief kopiert; Zeitgleichstand bleibt nach Ereignis-ID aufsteigend, auch bei neueste-zuerst. Eine geaenderte Abfrage liefert isolierte Kopien; gleiche Revision liefert keine Eintraege.
- Das Toast-HUD fragt den Besitzerstand nur bei neuer Revision ab und begrenzt weiter auf acht. Ablaufpruefung bestehender Toasts bleibt vor dem Abfrage-Guard. Controlleroberflaeche um den neuen Revisionsleser ergaenzt.
- Verifier Rot: Besitzer bot keine Revision; nach Owneraenderung bei zusaetzlichem Toast-Test **9/2** (stilles HUD fragte weiter); nach Guard **11/0**, Exit 0, ohne Fehler-/Leckzeilen (`%TEMP%/sb_r13_hud_green/engine.log`). Geprueft: Burst, ID-Gleichstand, alte/neue Reihenfolge, begrenzte Kopie, fremde Mutation, Duplikat, Kuerzung, Reset, stilles HUD und einmalige Anzeige.
- Bestehender `task_365_tactical_event_log_data_layer`: **24/0**, Exit 0, aber Assetladefehler und ObjectDB-/ein Ressourcenrest; nur Teilbeleg (`%TEMP%/sb_r13_task365/engine.log`). Keine isolierte Leistungsmessung.
- **Paket nicht abgenommen:** Das grosse Eventpanel ruft `get_live_tactical_event_log_feedback_snapshot` weiterhin vollstaendig ab und kopiert bei der Kontaktgruppierung alle Eintraege. Seine Filterung, kontaktabhaengige Fallbacks und scrollbare Historie duerfen nicht durch pauschales Abschneiden verloren gehen. Diesen Panelpfad gesondert optimieren und absichern.

## Panel-Teilschritt: Besitzerkopie nur bei Revision
Der Controller haelt eine private Kopie des Logbesitzers und erneuert sie bei Besitzerwechsel oder geaenderter Revision. Die Kontaktprojektion erhaelt diese intern und erzeugt weiterhin unabhaengige Ausgabe-Dictionaries; die oeffentliche Snapshot-API bleibt gegen fremde Mutation isoliert. Fallbacks und Auswahl werden weiter bei jedem Aufruf aus den aktuellen Daten berechnet, um zeitabhaengige Kontaktanzeige nicht an die Logrevision zu koppeln. Gameplaybesitz bleibt unveraendert.

Der neue echte Controller-/Panel-Pruefer zeigte vorher **2/1**, nachher **5/0**, Exit 0: wiederholter Owner-Snapshot bei ruhigem Log entfaellt, neues Ereignis erscheint, externe Mutation hat keinen Einfluss und ein ausgetauschter Besitzer invalidiert den Cache. `%TEMP%/sb_r13_panel_red/engine.log`, `sb_r13_panel_green3/engine.log`; beide Szenenlaeufe enthalten fehlende Terrain-/Assetimporte, der Nachherlauf 16 Fehlerzeilen ohne Skriptfehler. Bestehender `task_1066_mission_feedback_surface_delta_extraction` **8/0**, Exit 0, 18 Fehler-/Leckzeilen ohne Skriptfehler, darunter eine noch verwendete Ressource (`%TEMP%/sb_r13_task1066/engine.log`). Kein sauberer Gesamtbeleg und keine isolierte Zeitmessung.

**Weiter offen:** Die nachgelagerte Kontaktprojektion und Paneldarstellung kopieren und verarbeiten bei ruhigem Log weiterhin ganze Listen. Der Cache allein erfuellt die Planforderung nach ausschliesslich sichtbaren kopierten Eintraegen nicht. Filter, Kontaktgruppierung, ablaufende Fallbacks und die gesamte scrollbare Historie muessen bei der weiteren Umsetzung erhalten und gesondert nachgewiesen werden.

## Panel-Regression: Filter, Kontakte und Historie
Der echte Panel-Pruefer wurde um 24 abwechselnd zugeordnete historische Meldungen und zwei zusammengefasste Kontakte erweitert. **9/0**, Exit 0: aeltere passende Meldungen bleiben beim Teamfilter sichtbar, Kontakte werden gruppiert, ein Teamwechsel ohne neue Logrevision aktualisiert den Filter und die vollstaendige ungefilterte Historie bleibt scrollbar. Der Lauf `%TEMP%/sb_r13_panel_history2/engine.log` enthaelt weiterhin 16 Assetfehler ohne Skriptfehler; er belegt diese funktionalen Assertions, keine saubere Gesamtfreigabe. Die im vorherigen Abschnitt genannten Vollkopien in der Kontaktprojektion bleiben bestehen.

## Stiller Projektionspfad und Eigenimport
Der eigene vollstaendige Reimport von 737 GLB-Cacheeintraegen sowie fehlenden Bildimporten endete ohne ERROR-/SCRIPT-ERROR-Zeilen. Die Controlleransicht vergleicht nun Revision, Besitz, Panelrevision, Auswahl, Labels, Status und unabhaengig kopierte Gefechtsprojektionen; bei identischem Zustand wird der volle Kontakt-/Panelaufbau uebersprungen. Laufende zeitabhaengige Kontaktpersistenz wird stets neu ausgewertet. Aenderungen am Panel durch andere Aufrufer invalidieren den Guard; direkte Setzer invalidieren ihren Feedback-Signaturcache. Die Kontextdaten sind Darstellungs- und keine Gameplaywahrheit.

Gezielter echter Panelpruefer nach Import **13/0**, Exit 0: stille Kontaktprojektion, externe Panelaktualisierung, neues Ereignis, Mutation und Besitzertausch, alte gefilterte Historie, Kontaktgruppe, Filterwechsel ohne Ereignisrevision, Scrollen sowie aktiver und abgelaufener zeitabhaengiger Kontakt. `%TEMP%/sb_r13_guard_fullimport/engine.log` enthielt keine Asset-/Skriptfehler, jedoch ObjectDB-Leckwarnung und eine Ressource beim Exit; ein zweiter Lauf `%TEMP%/sb_r13_guard_final/engine.log` enthielt keine ERROR-/SCRIPT-ERROR-/WARNING-Zeilen. Leckfreiheit ist wegen der unterschiedlichen Laeufe nicht bewiesen. Bestehende Pruefer 1043 **14/0** und 1066 **8/0** meldeten jeweils Leck-/Ressourcenrest. Pruefer 883 **61/6** und 1159 mit fuenf Fehlern scheiterten im selben importierten Worktree bereits vor diesem Guard in exakt gleicher Anzahl und mit denselben Meldungen; Ursache offen, keine saubere Gesamtfreigabe.

**Noch offen:** Bei neuer Logrevision, veraendertem Kontext oder aktiver Kontaktpersistenz werden weiterhin die gesamten Ereignisse fuer Gruppierung/Anzeige kopiert und verarbeitet. Die Planforderung, nur sichtbare Eintraege zu kopieren, ist nicht vollstaendig umgesetzt; historische Eintraege und Filter duerfen bei einer künftigen Fensterung nicht verloren gehen. Kein isolierter Leistungsvergleich.

## Gegenprobe Controller-Lebenszeit
Der Controller-Diff aus Integrationscommit `69687541a` wurde fuer eine isolierte Funktionsgegenprobe temporaer angewendet und anschliessend wieder entfernt. Der Panelpruefer erreichte **13/0**, Exit 0, ohne Asset-/Skriptfehler, meldete beim Prozessende jedoch erneut eine ObjectDB-Leckwarnung und eine noch verwendete Ressource (`%TEMP%/sb_r13_guard_lifetime/engine.log`). Der Patch allein erklaert oder beseitigt diese restliche Meldung in diesem Lauf nicht; eine allgemeine Leckfreiheit ist nicht belegt.

## Verbleibendes Sichtfenster: technische Grenze
Eine rohe Owner-Abfrage mit `limit` oder `offset` kann das bestehende Panel nicht korrekt ersetzen: Die darzustellende Reihenfolge entsteht erst nach Kontakt-Zeitfenstergruppierung, moeglichem Kontakt-Fallback und Teamfilter. Eine Seite vor dieser Projektion koennte alte passende Meldungen oder Gruppenmitglieder verlieren. Im normalen Modus bleibt die gesamte Historie per ScrollContainer erreichbar; sichtbare Zeilen koennen durch Textumbruch unterschiedliche Hoehen haben. Pauschales Abschneiden oder feste angenommene Zeilenhoehen ist daher keine gleichwertige Umsetzung.

Ein moeglicher eigener Schritt braucht einen praezisen, unveraenderbaren Projektionsindex fuer alle logischen Gruppen (einschliesslich Gruppenmitglieder, Gleichstand, Team, Fallback und dynamischer Invalidierung), einen an Scrollposition und tatsaechliche Zeilenhoehen gebundenen Sichtbereich und eine begrenzte Abfrage der sichtbaren Datensaetze. Der Eventbesitzer behaelt seine Daten; der Projektionsindex ist eine ableitbare Darstellung und darf Besitzer-Dictionaries nicht beschreibbar herausgeben. Abnahme muss ausser den hier geprueften Faellen Scrollen zwischen unterschiedlich hohen Zeilen, Burst/Trim/Reset, Gruppen ueber Seitengrenzen, Selektion und zeitgesteuerten Fallback bei unveraenderter Ownerrevision abdecken. Diese Fensterung ist noch nicht implementiert; der stille Guard ist keine Erfuellung der Begrenzung auf sichtbare Kopien.

## Debug-Aufruf des Panel-Refresh
Ein expliziter Diagnosesnapshot verwendet den Rueckgabewert des Panel-Refresh. Da der stille Guard absichtlich keinen gesamten Snapshot zurueckgibt, liest dieser explizite Diagnosepfad bei Bedarf einen frischen isolierten Feedbacksnapshot; der periodische Panelpfad bleibt begrenzt. Der erweiterte Panelpruefer erreichte **14/0**, Exit 0 und weist einen nichtleeren Diagnose-Feedbackpfad nach. `%TEMP%/sb_r13_guard_debug_fix/engine.log` enthaelt keine Asset- oder Skriptfehler, jedoch die ObjectDB-Leckwarnung und eine beim Exit offene Ressource. Sichtfenster bei neuer Revision bleibt unveraendert offen.
