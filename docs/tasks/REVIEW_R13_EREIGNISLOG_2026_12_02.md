# R13: Taktisches Ereignislog revisionsbasiert lesen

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
