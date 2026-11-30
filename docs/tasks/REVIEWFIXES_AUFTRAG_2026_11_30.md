# Arbeitsauftrag an Opus · Reviewkorrekturen für SternenBuergerchen

**Projekt** SternenBuergerchen, Godot 4.6.2, Windows. **Auftraggeber** Björn. **Reviewbasis** `cbc63dc492c42cf597efcbebe54b8766bcfa419b`, am 30.11.2026 mit lokalem und veröffentlichtem Main abgeglichen. Nimm den Hash als Referenz für die Befunde. Ermittle den Integrationsstand für deine Arbeit neu.

## 1. Auftrag und Prioritäten

**Verbindlicher Teamauftrag für Opus:** Du führst die Reviewkorrekturen als Orchestrator mit Subagenten durch. Starte nach dem Basis- und Worktree-Abgleich die folgenden Arbeitsaufträge mit dem Agentenwerkzeug. Die Subagenten untersuchen die echten Aufrufer, setzen die bestätigten Fixes in ihren zugewiesenen Dateien um und liefern die vereinbarten Prüfnachweise. Du entscheidest über Zustandsbesitz, Modellwahl und Konflikte, prüfst die Rückgaben am Diff und verantwortest Integration und Gesamtabnahme.

- **Erster Subagent – Multiplayerkarten (N1, anschließend N3).** Übergib die sechs Produktkarten, Manifestprüfung und lokalen Hashabgleich. Erste Rückgabe sind der bestätigte Ablehnungspfad und der vorgeschlagene Test. Danach bearbeitet derselbe Agent Fix und Regression.
- **Zweiter Subagent – Flugbefehle (N2).** Übergib den Rundlauf vom Clientbefehl bis zur Quittung und zum nächsten Schiffsbefehl. Dieser Agent besitzt die betroffenen Snapshotfelder und seinen ENet-Test. Schnittstellen zu N1 stimmst du als Orchestrator ab.
- **Nächster unabhängiger Auftrag – Navigation (P2).** Sobald ein Platz frei ist, übernimmt ein Subagent den kalten Bewegungstick und den Zwei-Orte-Vergleich. Danach bündelst du die übrigen Pakete nach Dateizuständigkeit. Sind nur serielle Läufe möglich, bleiben die Arbeitsaufträge gleich.

Verwende bereits eingearbeitete Subagenten für zusammenhängende Folgearbeiten. Übergib jedem eine prüfbare Aufgabe und halte je Paket kurz fest, wer sie bearbeitet hat, mit welchem Modell und Reasoning und welchen Nachweis du abgenommen hast. Kleine Git-Abfragen kannst du selbst erledigen. Die unten beschriebene Sparregel steuert Modellstärke und Anzahl der Läufe; die Arbeit im Subagententeam ist Bestandteil des Auftrags.

Du bist der Orchestrator. Verantworte die Diagnose, den Zuschnitt der Änderungen, die tatsächlichen Spielpfade und die Integration der belegten Fixes. Drei Ergebnisse haben Vorrang: Alle sechs angebotenen Produktkarten funktionieren mit identischen Installationen im Multiplayer. Ein Client kann nach einem bestätigten Flugauftrag sofort den nächsten gültigen Befehl für sein Schiff geben. Der erste Anflug und der erste Bewegungsauftrag auf einer großen Karte halten die laufende Simulation während der Geländevorbereitung bedienbar.

Danach folgen Übersicht beim Zoomen, Multiplayer-Lobby, Transportzustand, Einsatz-Continue und korrekte Nebenauftragsbelohnungen. Bei Snapshot-Versand und Autosave ist der teure Codepfad bekannt, seine Kosten auf dem aktuellen Stand sind offen. Miss dort zuerst. Leite aus einem Messbefund einen begrenzten Fix ab, sofern er sich fachlich begründen und am selben Fall überprüfen lässt.

Die Oberfläche wird parallel überarbeitet. Layout, Gestaltung und Bedienkonzepte liegen bei diesem anderen Arbeitsstrang. Wenn ein fachlicher Fix eine schmale Übergabestelle in einer gerade bearbeiteten Datei braucht, stimme die Dateizuständigkeit ab oder bereite den Owner und seine Tests isoliert vor. Halte den betroffenen Integrationspunkt offen, bis er im echten Aufrufer sitzt und geprüft ist.

**Für die Aufteilung des Missionscontrollers gibt es einen eigenen Auftrag.** Übernimm die Begleitdatei `STERNENBUERGERCHEN_OPUS_MISSIONSCONTROLLER_2026-11-30.md` als eigenständigen Task unter `docs/tasks/`. Vermerke die Abhängigkeiten zu den Transportfixes. Die Durchführung beginnt in einem eigenen Arbeitsgang mit eigenem Branch und konzentriertem Team. Während der Reviewfixes sind nur die für den jeweiligen Befund erforderlichen Eingriffe in den Controller vorgesehen.

## 2. Sparsame Modell- und Reasoningwahl

Verwende die **günstigste verfügbare Kombination, die die Aufgabe voraussichtlich in einem Durchlauf zuverlässig lösen kann**. Prüfe die tatsächlich verfügbaren Modelle und Denkstufen deiner Umgebung. Die Stufen in dieser Tabelle bezeichnen Fähigkeiten. Fehlt eine eigene Reasoning-Einstellung, wähle das passende Modell und einen entsprechend begrenzten Auftrag. Wenn der Orchestrator eine kleine Frage per Git-Abfrage oder durch Lesen einer Funktion selbst beantwortet, erledige sie direkt.

| Aufgabe | Einstieg | Wann höher gehen |
|---|---|---|
| Dateigrößen, Referenzen, Aufrufer, Commitherkunft, vorhandene Tests und deren Assertions erfassen | Kleinstes geeignetes Modell, niedrigstes Reasoning. Mehrere gleichartige Abfragen in einem Lauf bündeln. | Dynamische Godot-Aufrufe, Szenenverdrahtung oder widersprüchliche Belege machen eine Zuordnung unsicher. Dann gezielt den fraglichen Pfad mit mehr Reasoning verfolgen. |
| Klar lokalisierter Fix mit vorhandenem Contract, etwa gemeinsame Belohnungsformatierung oder drei Snapshotfelder | Kleines Modell mit niedrigem Reasoning, wenn Ein- und Ausgabe sowie Rückfallwerte feststehen. Sonst mittlere Stufe. | Sobald die Änderung mehrere fachliche Owner, Altstände oder die Reihenfolge von Hostannahme und Clientbestätigung berührt. |
| ENet-Integration, Lebenszyklus zweier Orte, Save/Continue, Cache-Invalidierung, Messung eines Hauptthread-Hängers | Fähiges mittleres Modell, mittleres Reasoning. Ein Bearbeiter verfolgt den Fall vom Eintrittspunkt bis zur Messung. | Unklare Zuständigkeit, konkurrierende Kartenrevisionen, Worker-Abbruch, verlorene Quittungen oder inkonsistente Restore-Daten rechtfertigen starkes Modell und hohes Reasoning von Anfang an. |
| Entscheidungen zu Autorität, Veröffentlichung eines Restore-Kandidaten, Threadgrenzen, Datenmigration und Missionscontroller-Aufteilung | Opus oder vergleichbar starkes Modell; hoch bei offenem Design. Die Entscheidung kurz festhalten. | Für mechanische Folgeänderungen wieder herunterstufen, sobald Schnittstelle und Abnahmetest eindeutig sind. |

**Wiederholungsregel:** Ein Fehllauf mit neuer, konkreter Erkenntnis kann einen gezielten zweiten Versuch rechtfertigen. Liefert der erste Lauf Vermutungen, übersieht den produktiven Aufrufer oder schlägt nur einen breiteren Umbau vor, übernimmt Opus die Diagnose oder eskaliert genau diese Teilfrage. Starte keine Kette gleich beauftragter Kleinmodelle. Ein roter Regressionstest mit nachvollziehbarer Ursache ist ein Ergebnis und kein Grund für einen Modellwechsel.

**Delegation:** Ein Bearbeiter pro schreibendem Dateibereich. Halte z. B. Manifestidentität und Lobby-Cache in einer Hand, beide Transportfixes koordiniert und die beiden Render-Aufgaben im selben Geländezweig. Parallelität lohnt sich bei unabhängigen Dateien und lesenden Inventuren. Schwere Godot-Läufe und vergleichende Benchmarks auf diesem Rechner zeitlich trennen. Übergebe nur Basis-SHA, Ziel, relevante Symbole, erwartetes Verhalten, Prüfkriterium und ausgeschlossene Dateien. Als Rückgabe genügen Befund, Diff/Commit, konkreter Nachweis und Restunsicherheit. Eine knappe Angabe zu Modell, Reasoning und Grund einer Eskalation reicht im Taskbericht.

## 3. Arbeitsbeginn und Schutz der parallelen Arbeit

1. Lies `AGENTS.md`, `docs/PROJECT_BRIEF.md`, `docs/ARCHITECTURE.md`, `docs/CODEX_RULES.md` und `docs/IMPLEMENTATION_STATUS.md`. Ziehe Roadmap, Task und Contracts für das aktuelle Paket hinzu. Für die ersten Pakete sind insbesondere `docs/dev/multiplayer_editor_map_transfer_contract.md`, `multiplayer_snapshot_replication_contract.md`, `multiplayer_world_runtime_contract.md` und `native_navigation_runtime_contract.md` maßgeblich.
2. Erfasse mit `git worktree list --porcelain`, lesendem Status und Branchvergleich, wo Opus, Fable und die Oberfläche gerade arbeiten. Prüfe für jedes Paket, ob der Fix inzwischen integriert ist oder auf einem aktiven Zweig schon entsteht. Ein Commitname allein genügt als Nachweis nicht.
3. Bestimme die gültige Integrationsbasis nach Repositoryregeln. Vergleiche ihren Inhalt mit dem Reviewstand. Fehlen ihr die untersuchten Funktionen, kläre die Abweichung über die laufende Integration, bevor du dort implementierst. Nutze eigene `task/...`-Branches und eigene Worktrees. Kein Pull, Checkout, Reset, Stash, Rebase, Import oder Aufräumen in fremden Arbeitskopien. Nutze isolierte Testprofile für `user://`. Bewahre die Spielstände des Nutzers.
4. Lege je unabhängig integrierbarem Paket eine kurze Task-Datei an oder ergänze eine passende vorhandene. Halte Ursache, Umfang, Contracts, betroffene Dateien, Abnahme, Prüfweg und Risiken fest. Ist ein Befund bereits behoben, dokumentiere den aktuellen Commit und den Test durch den realen Aufrufer. Überspringe doppelte Implementierung.
5. **Aktueller Parallelstand vom 30.11.:** Im Hauptcheckout erschien während der Übergabe eine uncommittete Ergänzung unter „Bei Tasks aus Reviews gilt“. Sie enthält bereits Björns Regel zur freien Benennung struktureller Probleme und zum eigenen Umsetzungstask. Überlasse diesen Diff seinem Bearbeiter. Prüfe beim Start den dann integrierten Wortlaut. Übernimm die folgenden Punkte nur soweit sie dort noch fehlen; stimme eine Ergänzung mit dem aktuellen Bearbeiter ab. Ein eigener Doku-Commit ist sinnvoll, wenn auf deinem Zweig noch eine Änderung erforderlich ist.

> - Reviews dürfen und sollen strukturelle Probleme frei benennen. Beschreibe die betroffenen Zuständigkeiten, einen konkreten Spielpfad und die Auswirkung.
> - Die Umsetzung struktureller Umbauten wird als eigener Task mit Ziel, Zustandsbesitz, Umfang, Verträglichkeit und Abnahmekriterien geplant. Ein fachlicher Fix dokumentiert, welchen Zustand er aus dem betroffenen Controller herauslöst oder weshalb sein Zustandsbesitz unverändert bleibt.

## 4. Pflichtnachweis für **jeden** Fix

Schreibe direkt in den Taskbericht, jeweils eine Zeile pro eigenständigem Fix. Diese Tabelle ist auch die Übergabe für den späteren Controller-Task.

| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher → nachher | Was verlässt den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|
| Beispiel Flugauftrag | Vom Host angenommene Anflugart und lokale Anzeige der ausstehenden Bestätigung | Tatsächlichen Host-Owner und Clientprojektion benennen | Wenn nur das Drahtformat korrigiert wird: **keiner**. Der Host bleibt Owner. | Controller liest die Projektion für die Bestätigung | Zwei Peers, nächster Befehl angenommen |
| Beispiel Pilot | Entscheidung je Schiff über die nächste Absetzung | Feld, aufnehmenden Transport-Owner und Checkpointfeld ausdrücklich nennen | Das tatsächlich entfernte Feld nennen. Bleibt es zunächst im Controller, „keiner“ und Folgepunkt mit Begründung eintragen. | Command setzen, Projektion lesen | Speichern, neuer Szenenaufbau, nächste Absetzung |

Unterscheide Gameplay-Wahrheit, reine Anzeige und kurzlebigen Ablaufzustand wie eine ausstehende Clientquittung. Bei einem Fix außerhalb des Controllers ist **„keiner – der Fix betrifft …“** eine vollständige Antwort. Eine umbenannte oder weiterhin parallel gepflegte Kopie gilt nicht als Übernahme durch einen Owner.

## 5. Arbeitspakete

### N1 · Alle angebotenen Produktkarten lokal im Multiplayer nutzbar machen

**Befund.** In `scripts/mission/productive_ground_maps.gd` stehen sechs Karten unter `SELECTABLE`. Satellit, Handel und Windbruch sind am Reviewstand 25.050.982, 25.131.522 und 25.214.860 Byte groß. `multiplayer_map_manifest.gd::verify_manifest` wendet die Transfergrenze von 4.194.304 Byte schon auf deren Identitätsnachweis an. `check_local_map` prüft dieses Manifest vor der installierten Datei. `multiplayer_world_runtime.gd::open_location` verwirft den Ort. Prüfe auch den primären Start über Session und Welt.

**Umsetzung.** Behandle den Hashabgleich installierter, bekannter Produktkarten und die Annahme übertragener Kartendaten als getrennte Entscheidungen. Verwende die vorhandenen Produktpfade, kanonischen Hashes und Sessionkontexte. Die bisherige Größenbegrenzung für Downloads, ausdrückliche Zustimmung und die Prüfung des tatsächlich empfangenen Inhalts gelten weiter. Ein global angehobener Grenzwert würde den falschen Pfad öffnen.

**Abnahme.** Iteriere über die echte Auswahl und zeige für alle sechs Dateien erfolgreiche lokale Identität bei Host und Client. Prüfe primären Missionsstart und zusätzlichen Ort mit einer großen Produktkarte bis zum READY und zum ersten nutzbaren Zustand. Prüfe fehlende Datei, abweichenden Hash und zu große Downloadnutzlast auf dem vorgesehenen Ablehnungspfad. Ausgangspunkte: `playtest_20261105_multiplayer_gm01_manifest_verifier.gd` und `shared_team_multimap_enet_verifier.gd` unter `scripts/tests/`.

### N2 · Flugbefehle vollständig replizieren und quittieren

**Befund.** `multiplayer_snapshot_contract.gd::_normalize_mission_drop_cards` übernimmt den Winkel, verwirft am Reviewstand aber `approach_style`, `approach_path` und `arrival_mode`. Die ausstehende Clientquittung im produktiven `scripts/tests/mission_tactical_sandbox_controller.gd` vergleicht genau diese Werte. „HOST OK“ kann in die achtsekündige Befehlssperre führen.

**Umsetzung.** Verfolge einen Befehl einmal durch Client, Hostannahme, Aufbau der Schiffskarte, Normalisierung, Teamprojektion und Clientanwendung. Verwende bestehende Normalisierung und Standardwerte. Das Kommando gehört zum adressierten Schiff. Bewahre die Hostautorität, die bestehende Zuordnung von Command-ID zu Quittung und die Verträglichkeit mit fehlenden optionalen Feldern.

**Abnahme.** Zwei echte Peers. Stelle vom Client für jedes der drei Felder einen zulässigen Nichtstandardwert ein. Prüfe Hostzustand, empfangenen Wert und Freigabe des nächsten gültigen Befehls nach Eingang des passenden Snapshots, innerhalb des bestehenden Timeouts. Ein fremdes Schiff oder eine veraltete Antwort darf die Quittung nicht auslösen. Lies mindestens den bestehenden `air_arrival_circle_verifier.gd`; sein Hosttest allein deckt diesen Rundlauf nicht ab.

### P1 · Die erste Kartenkonfiguration während des Anflugs entkoppeln

**Befund.** In `meta_layer_flow.gd` wartet der Anflug zunächst korrekt auf das Hintergrund-Parsen. Anschließend erzeugt er eine versteckte Ansicht und ruft `configure_terrain_resource_prefill` synchron auf. Diese Methode geht in `terrain_map_3d_view.gd::configure_from_map`. Der Bericht `docs/gelaende/a4-ladezeit-bericht-20261129.md` nennt 8,9 s Einrichtung bei 28,7 s Gesamtvorbereitung für die Satellitenprobe. Das ist ein historischer Messpunkt.

**Umsetzung.** Miss Parsen, Einrichtung, Worker-Wartezeiten und Hauptthread-Übernahme getrennt. Beginne bei der größten nachgewiesenen Blockade. Reine Datenarbeit kann auf einer stabilen Eingabekopie im Worker laufen; Szenenknoten, Veröffentlichung und Godot-Operationen mit Hauptthreadbindung bleiben beim zuständigen Thread. Budgetiere notwendige Übernahmen über mehrere Frames. Erhalte Fortschritt, Abbruch, die Begrenzung gleichzeitiger Vorbereiter und die Zuordnung zu Schiff, Karte und Revision. Prüfe, was geschieht, wenn beim Abschluss eines alten Jobs bereits ein neuer Anflug läuft.

**Abnahme.** Gleicher Buildmodus, Karte, Zoom, Landschaftsschalter und möglichst vergleichbare Rechnerlast vor und nach dem Fix. Protokolliere Gesamtdauer sowie p95 und Maximum der Hauptthread-Frames ab Anflugbeginn. Ein während der Einrichtung ausgelöstes Eingabe- oder Abbruchereignis muss vor Abschluss der gesamten Einrichtung verarbeitet werden. Prüfe Abbruch, erneuten Anflug und erfolgreiche Erstsortie. Behalte Mesh-Gleichheit und Geländeplatzierung bei. Ein verlängertes Timeout belegt keine Verbesserung.

### P2 · Erreichbarkeitsdaten pro Karte besitzen und rechtzeitig vorbereiten

**Befund.** `hex_movement_command_runtime.gd` ruft beim ersten Auftrag ohne Route `TerrainConnectivity.for_registry` vor dem Navigationsbudget auf. `terrain_connectivity.gd` hält einen einzigen statischen Cache-Eintrag. Der A4-Bericht nennt 373 ms Aufbau auf 131.072 Feldern. Zwei aktive Registries können sich verdrängen. Auch Änderungen an Deckung oder Sicht erhöhen die bisher herangezogene Registry-Revision.

**Umsetzung.** Lege den Lebenszyklus der Daten an die konkrete Karte oder Registry. Ermittle, welche Änderungen die Begehbarkeit, Rampen und Kanten wirklich verändern. Halte die vorhandene budgetierte Suche als korrekten Weg verfügbar, solange eine neue Komponententabelle entsteht, oder verwende eine nachweislich begrenzte Vorbereitung. Eine veraltete Komponente darf keinen möglichen Weg endgültig als unerreichbar abweisen. Speicher bei Ortsende freigeben.

**Abnahme.** Kalter erster Befehl auf Satellit; danach abwechselnd Befehle an zwei gleichzeitig aktive Orte. Miss jeweils den **gesamten** Tick sowie Anzahl und Anlass der Neuaufbauten. Prüfe eine reine Deckungs-/Sichtänderung, eine tatsächlich neu geöffnete oder gesperrte Verbindung und das Entladen/Neuladen. Vergleiche Entscheidung mit der bestehenden Wegsuche. Die Vorwärmung in `massif_enemy_unreachable_probe.gd` darf den kalten Messfall nicht verdecken.

### P3 · Ersten Wechsel auf die Geländeübersicht ohne blockierendes Warten ausführen

**Befund.** `terrain_map_3d_view.gd::_build_landscape_overview` wartet bei noch ausstehender Berechnung auf den gesamten Job. Für das erste Herauszoomen ohne Kriegsnebel sind 0,58–0,62 s für ein Einzelbild dokumentiert. Der eingeschwungene Betrieb derselben Zoomstufe lag bei 4,2–5,4 ms p95.

**Umsetzung und Abnahme.** Während die Übersicht rechnet, den gültigen Ausschnitt weiter anzeigen. Fertigstellung abfragen und die Mesh-Übernahme zeitlich begrenzen. Rasches Heraus- und Zurückzoomen, Kartenwechsel bei laufendem Job sowie aktiven Kriegsnebel prüfen. Keine verdeckten Gebiete zeigen. Miss den ersten Übergang separat vom eingeschwungenen Mittel und prüfe die Aufnahme bzw. Checksummen gegen den bisherigen Stand. Mit P1 sequenzieren, wenn dieselbe Datei bearbeitet wird.

### N3 · Unveränderte Karten bei Lobbyänderungen wiederverwenden

**Befund.** `multiplayer_lobby_screen.gd::_on_lobby_setup_changed` aktualisiert das Manifest auch beim Tippen im Spielernamen. `multiplayer_map_manifest.gd::build_manifest_for_map` liest den Text und lädt für den Namen erneut das gesamte Terrain. Bei den großen Karten wird dieser Aufwand schon vor der Größenprüfung fällig.

**Umsetzung und Abnahme.** Trenne Kartenidentität und veränderliche Lobbymetadaten. Beim Wechsel der Karte, der relevanten Szenariodatei oder ihres Inhalts muss der neue Hash in die Sitzung gelangen. Prüfe mit Lese-/Parsezähler: Mehrere Zeichen im Namen, Teamwechsel und Portänderung lösen nach der ersten Erfassung **null** erneute Terrain-Ladevorgänge für dieselbe unveränderte Karte aus. Prüfe Wechsel zwischen zwei Karten und eine inhaltlich veränderte Testkopie. Die Prüfung eines erhaltenen Inhalts bleibt verbindlich. Mit N1 auf derselben Manifestbasis bearbeiten.

### S1 · Turmschützensitz in der Personal- oder Transportlaufzeit führen

**Befund.** `homebase_screen.gd::_gunner_by_craft` speichert die Belegung. `base_personnel_runtime.gd::_checkpoint_transport_context` fragt die Ansicht beim Export, der Runtimeadapter schreibt die Belegung beim Laden dorthin zurück. Der vorhandene `gunner_checkpoint_20261128_verifier.gd` prüft einen positiven Rundlauf mit Bildschirm.

**Umsetzung und Abnahme.** Identifiziere den vorhandenen Owner für die Zuordnung Person ↔ Sitz ↔ Schiff. Überführe nur diese Belegung. Die Ansicht sendet einen Befehl und liest die Projektion. Prüfe Besetzen, Wechsel, Freigabe, anderweitig zugeteilte Person, alten Checkpoint ohne Feld und Speichern/Laden mit belegtem Platz. Ergänze einen Test, in dem der Owner ohne vorhandenen HomebaseScreen den Platz exportiert und wiederherstellt. Dokumentiere präzise, dass der entfernte Zustand aus dem **HomebaseScreen** kommt, sofern der Missionscontroller hier keinen Zustand abgibt. Mit der aktiven UI-Arbeit am dünnen Aufrufer koordinieren.

### S2 · Pilotenentscheidung beim Einsatz-Continue erhalten

**Befund.** `_pilot_stays_aboard_by_craft` steuert die nächste Absetzung im Missionscontroller. `transport_checkpoint.gd` exportiert die aktuelle Besatzung, die gewählte Folgeregel fehlt. Nach Szenenneuaufbau gilt wieder der Standard „Pilot bleibt an Bord“.

**Umsetzung und Abnahme.** Bestimme den Transport-Owner für diese Entscheidung pro Schiff und den Rückfallwert für alte Stände. Erhalte die Trennung zwischen der aktuellen Position des Piloten und der Entscheidung über die nächste Absetzung. Test: „Pilot steigt mit aus“ wählen, stabilen gelandeten Einsatz über den normalen Menüpfad speichern, Szene neu erzeugen, über Continue laden, nächste Absetzung auslösen und Personenidentität und Ergebnis prüfen. Gegenprobe mit Standardwert, altem Stand und unabhängigem zweitem Schiff auf der Ebene, die mehrere Schiffe unterstützt. Ein kompletter zweiter Speicher-/Ladezyklus prüft den erneuten Export. Bestehende Einschränkungen des aktiven Speicherns bleiben Teil des Vertrags; eine Orbiterweiterung wäre ein anderer Auftrag. Ausgangspunkt: `pilot_aboard_save_20261128_verifier.gd`.

### B1 · Nebenauftragsbelohnung aus dem Buchungsergebnis melden

**Befund.** Die Versorgung kennt `side_items_booked` und `side_items_pending`. Der produktive Abschluss in `singleplayer_runtime_adapter.gd::_side_job_message` verwendet zusätzlich die versprochene Menge. Der direkte Test `side_jobs_nachtrag_verifier.gd` prüft den anderen Formatter in `singleplayer_supply_state.gd`.

**Umsetzung und Abnahme.** Eine fachliche Quelle für die tatsächlich gebuchten Mengen, ein vom Spiel und Test benutzter Meldungspfad. Erhalte Credits, Ruf, Rekruten und wiederholbare Auftragsbelege. Falls der gemeinsame Formatter eine Person namentlich ankündigt, gleiche den Namen mit dem wirklich aufgenommenen Kaderprofil ab. Prüfe über den Missionsabschluss für leeres, teilweise gefülltes und volles Lager die exakten Mengen im Lager, im ausstehenden Bestand und in der Meldung. Eine wiederholte Abschlussquittung darf weder erneut buchen noch doppelte Meldungen erzeugen. Contract: `docs/dev/side_jobs_n1_design.md`.

### M1 · Hostkosten bei mehreren Orten und Teams messen

Die normale Simulation ruft `simulation_root.gd::_broadcast_tick_state` zum Tickende auf. Aktive Orte mit Empfängern bauen einen Gesamtstand; pro vertretenem Team folgen Sichtprojektion, Serialisierung, Kompression und Versand. Der vorhandene `multiplayer_snapshot_performance_harness.gd` misst direktes Build/Apply. Der echte `shared_team_multimap_enet_verifier.gd` beantwortet Funktionsfragen.

Vergleiche im normalen Sendepfad einen Ort/ein Team mit zwei Orten/mehreren Teams. Halte sichtbare Einheiten, aktive Empfänger, Testdauer, Rechnerlast und Build fest. Miss komplette Host-Tickzeit p50/p95/max, Projektions- und Packzeit, Wire-Bytes/s, vollständig angewendete Snapshots/s und ausstehende/verfallene Teilstände. Gruppierung nach Team, Sichttrennung, READY-Grenzen, zuverlässige Vitaldaten und Rejoin müssen erhalten bleiben. Wenn das beobachtete Budgetproblem eine Änderung rechtfertigt, zuerst den dominanten Anteil isolieren. Eine pauschale Absenkung der Senderate ohne Prüfung von Befehlsgefühl, Snapshotalter und Sichtwechsel reicht als Lösung nicht.

### M2 · Aktiven Autosave im vollständigen Spielpfad profilieren

`meta_layer_flow.gd` stößt den aktiven Autosave aus `_process` an. `campaign_start_configuration.gd::save_active_checkpoint`, `campaign_active_checkpoint_store.gd` und die Welt-/Szenenvorprüfungen konvertieren und validieren Daten mehrfach und lesen den Heimcheckpoint wiederholt. Beim erfolgreichen Speichern folgen Schreiben und Flush.

Miss im isolierten Profil mit einem gültigen, fortgeschrittenen gelandeten Einsatz den echten Autosave einschließlich Capture, Heimdateizugriffen, Normalisierung, beiden Validierungen und Schreiben. Erfasse Dateigröße, Anzahl der Lesevorgänge und längsten Frame. Bevorzuge als erste Optimierung die Wiederverwendung eines unveränderlichen, nachweislich identischen Heimstands innerhalb **eines** Speichervorgangs. Bei asynchroner Verarbeitung sind Eigentum an der Kopie, Ablehnung veralteter Ergebnisse und atomare Veröffentlichung explizit zu prüfen. Teste Fortsetzen über frische Szene, Schreibfehler und weiterhin lesbaren letzten gültigen Stand. Weise gemessene Verbesserung oder begründeten Verzicht separat aus.

## 6. Integration, Reihenfolge und Übergabe

- **Erste Integrationsrunde:** N1 und N2 priorisieren. Parallel kann ein unabhängiger Bearbeiter P2 vorbereiten. P1 und P3 koordinieren; Messläufe nacheinander. N3 lässt sich auf abgeschlossenem N1 überprüfen.
- **Zweite Runde:** S1 und S2 mit den tatsächlichen Personal-, Transport- und Speicherpfaden; B1 ist unabhängig integrierbar. M1 braucht einen funktionierenden Mehrortaufbau, M2 einen gültigen Einsatzcheckpoint.
- **Je Paket:** Auf aktuellem Integrationskandidaten prüfen, kleine überprüfbare Commits, beobachteten Fehler vor und Verhalten nach dem Fix festhalten. Bei einem bereits behobenen Fehler den vorhandenen Fix und die Abnahme übernehmen. Einen im Arbeitszweig grünen Test getrennt vom Lauf des integrierten Kandidaten ausweisen. Fremde Änderungen beim Zusammenführen respektieren.
- **Abschlussbericht an Björn:** Tabelle der Pakete mit Ausgangsbefund, Ergebnis, Commit/Branch, Controller-Zustandszeile und aussagekräftigstem Test. Performancewerte mit Einheit, Szenario und Vergleich; eigene Messungen von alten Projektwerten unterscheiden. Fehlende ENet-, Continue- oder Lastabnahmen direkt am Befund ausweisen. Kurz aufführen, welche strukturellen Fragen im eigenständigen Missionscontroller-Task liegen und auf welchen integrierten Stand dieser aufsetzen soll.
