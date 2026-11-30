# Eigener Task für Opus · Den produktiven Missionscontroller aufteilen

> **Status 30.11.2026:** geplant, nicht begonnen. Übernommen aus der Begleitdatei zum Reviewfix-Auftrag (`REVIEWFIXES_AUFTRAG_2026_11_30.md`).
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
