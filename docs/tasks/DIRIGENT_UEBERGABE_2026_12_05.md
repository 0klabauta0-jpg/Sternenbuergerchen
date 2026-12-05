# Dirigenten-Übergabe 2026-12-05

Stand `origin/main` = `642f62f44` (Paket C). Diese Datei ersetzt den langen Verlauf des alten Dirigenten. Die Nutzerentscheidungen stehen in Abschnitt 1, die offenen Punkte in Abschnitt 3.

## 1. Rolle und Regeln des Dirigenten

- **Dirigent** heißt: Sitzungen starten, ihnen Aufträge und Dateibesitz zuteilen, ihre Zweige pushen, sie archivieren und ihre Worktrees austragen. Selbst setzt der Dirigent nichts um. Nutzer-Zitat: „Übernimm bitte auch das Pushen … Dass sie nacheinander pushen, wenn sie Bereitschaft dazu melden.“ und „Übernimm bitte auch das Archivieren und so.“
- **Push-Protokoll:**
  1. Die Sitzung rebast auf `origin/main`, lässt ihre kurzen Prüfer laufen, hängt den Status bytegenau an `docs/IMPLEMENTATION_STATUS.md` an (die Datei ist kein gültiges UTF-8) und meldet „pushbereit: <Zweig> <Commit>“.
  2. Der Dirigent prüft:
     - `git fetch -q origin`
     - `git merge-base --is-ancestor origin/main refs/heads/<zweig>`
     - `git diff --stat origin/main...<zweig>`
     - Dateien außerhalb des zugeteilten Besitzes ansehen, ebenso Prüfer, deren Erwartungen geändert wurden (sie müssen auf einem Vertrag beruhen).
     - Bildbelege selbst ansehen und Bilder mit weißen oder pinken Flächen verwerfen. Das passiert, wenn der Importcache leer ist.
  3. `git push origin refs/heads/<zweig>:refs/heads/main` (nur Fast-Forward), danach lokal `git merge --ff-only origin/main`. Ist kein Fast-Forward möglich: „bitte neu rebasen“.
- **Austragen:**
  1. Die Sitzung räumt auf: `.godot`, Profile, Logs.
  2. Prüfen, dass der Worktree keine getrackten Änderungen hat und dass alle ungetrackten Dateien außer `.import` auch im Hauptcheckout vorhanden sind.
  3. `archive_session`: Beim ersten Aufruf ergänzt ein Hook das Feld `session`. Den Aufruf dann mit genau diesem Input wiederholen.
  4. `git worktree remove --force`. Bleibt ein Rest, `Remove-Item -Recurse` auf genau diesen Pfad.
  5. `git branch -D claude/<w>`, nur wenn der Zweig in `origin/main` enthalten ist.
  6. `git worktree prune`, danach den Platz auf C: messen.
- **Modelle:**
  - Kein Fable für Restarbeit.
  - Opus für Ablauf-, Netz-, Bewegungs- und Speicherlogik. Für Designfragen ist hohes Reasoning auf Opus vom Nutzer freigegeben.
  - Sonnet für Textarbeit, Haiku oder Sonnet für Suche.
- **Prüfer:** kurze Prüfer je Befund, rot → grün. Keine langen Läufe ohne Ankündigung, keine Nachläufe über 30 Minuten; stattdessen als offen vermerken. Höchstens zwei lange Godot-Läufe gleichzeitig.
- **Dateibesitz:** Jede Sitzung bekommt eine Liste eigener und gesperrter Dateien. `mission_tactical_sandbox_controller.gd` (ca. 36.700 Zeilen) darf nur eine Sitzung gleichzeitig bearbeiten.
- **Fremdes nicht anfassen:**
  - Godot-Prozesse `clinic-view-probe` vom 04.12. (PID 33536, 49564)
  - `C:\dev\SternenBuergerchen-worktrees\*`
  - alte `task/*`-Zweige
  - den gesperrten Restordner `.claude/worktrees/agent-a53187e656e2166f6`
- **Weiterleiten statt ausführen:** Wurde eine Aktion bei einer Sitzung blockiert, führt der Dirigent sie nicht stellvertretend aus. Er legt sie dem Nutzer vor.
- **Begriffe (C5, Nutzerentscheidung), festgehalten in `docs/dev/player_terminology_contract.md`:**
  - Trupp aus Operatoren, Kurzform FT1
  - „Dropship“ ist die Rolle, „Entermesser“ der Typ. Anzeige: „Dropship 1 · Entermesser“
  - Credits, Halten, Nehmen, GO
  - Kompass NW/NE/SW/SE mit deutschem Wort im Tooltip

## 2. Laufende Sitzungen bei der Übergabe

- `usability-c-texte` (local_04e2bb88-c889-4ea1-b47b-3d666e513527): Gepusht, räumt auf. Danach archivieren und den Worktree `usability-c-texte-e8e830` austragen.
- `karten-grundflaeche` (local_a0238478-4d25-4665-b339-ed3a5726c6f7): Gepusht und aufgeräumt. Die App hält die Sitzung für den Nutzer fest; er archiviert sie selbst. Danach den Worktree `karten-grundflaeche-8ea7e5` austragen und den Zweig löschen.

Beide wurden vom alten Dirigenten gestartet. Ihre automatischen Turn-Notizen gehen weiter dorthin, ihre `SendMessage`-Meldungen an die Adresse, die ihnen genannt wird.

## 3. Offene Punkte (nach Spielbarkeit sortiert)

### Wartet auf Nutzerentscheidung
- **L2:** Die Anflugprüfer brauchen einen landbaren Platz in Batteriereichweite. Möglich sind eine neue Landefläche auf GM02 (Spielinhalt) oder eine eigene Prüfkarte. Siehe `docs/tasks/LOBBY_LANDEPRUEFUNG_2026_12_05.md`.
- **E5 Übergänge:** Ideenliste in `docs/tasks/USABILITY_M1_PAKET_E_2026_12_05.md`. Tripo-Aufträge kosten Credits und laufen nur nach Freigabe.
- **Paket F** (Volltanken, Zeitbeschleunigung, Tasten umbelegen, Speicherplätze usw.): nur vorgemerkt in `docs/tasks/USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md`.
- Älter: KE7 (Designfrage), Frage „4 statt 8 Landemassive“.

### Spielbarkeit, klein bis mittel
- **A6 / L3:** Der Kampagnenklick prüft nur 7 Zellen, der Anflug dagegen den ganzen Rumpf. Der Knopf „Landen“ fehlt deshalb spät oder unerklärt. Das soll schon beim Klick gemeldet werden.
- **A3:** „Ausführen (G)“ ist nach dem zweiten Rechtsklick grau, ohne Meldung. Nicht nachgestellt, liegt im Controller.
- **A4-Rest:** Ein einfacher Klick auf ein Namensschild der Sternkarte wählt nicht (`star_map_canvas.gd`). Die Hinweise sagen deshalb vorerst „Doppelklick“.
- **Kampagnen-Durchlauf:** `campaign_intro_loop_smoke` 115/1. Kaufen und Tanken sind gesperrt, weil die Landung nicht in der Versorgungsfläche liegt; das ist möglicherweise ein echter Spielfehler. Dazu `playtest_20261109` 43/1 (das Halten an ship_return startet nicht) und `campaign_five_actual_sorties` 252/1 (Zeitlimit im Windbruch-Einsatz).
- **Hängende Prüfer:** `craft_loss_crew` und `campaign_bankruptcy` (Ursache offen; Gegenmessung unvollständig, siehe Paket-C-Task).
- **L1:** Ein Lobby-Szenario mit gebundenen Interaktionen. Damit wird die letzte Zeile von `task_1104…` grün (heute 18/1).

### Texte, Begriffe (Rest aus Paket C)
- „GO drücken“ in `scripts/ui/mission_context_cursor.gd` (Auftragskarte im Einsatz).
- C5-Rest: „Cr“ in `singleplayer_supply_state.gd`, `singleplayer_services_presenter.gd` und `polisa_station_screen.gd`; „Fireteam“ und „Ausführen“ in `data/campaign_hint_arrows.json`.
- C6-Rest: „bestaetigt“ u. a. in denselben Dateien und in `selected_fireteam_decision_presenter.gd`. Der Ablehnungs-Tooltip im Mehrspieler ist englisch.
- C2-Rest: Tooltips im Controller sind englisch oder in Umschrift.
- D1: Die Untermenü-Verschiebung und das „?“ mit der Maus bestätigen (rot nicht nachgestellt).

### Optik
- D7: RRR-Service grün auf dunkelgrün statt Petrol. Die Sternkarte hat zwei Aufbauten (Basis: Feld rechts, Flug: Feld unten).
- D8-Rest: Die Ortssymbole der Sternkarte haben keine Legende und keinen Tooltip.
- Weitsicht der Heimatbasis: Das feine Hexraster zeichnet die Parallelogrammfläche noch schwach nach. Siehe `docs/tasks/KARTEN_GRUNDFLAECHE_ISO_2026_12_05.md`.
- Polisa: Die Deckelflächen über den toten Räumen sind flach und einfarbig. Ein Muster wäre optional.
- E1: Ein erzählter Einsatzverlauf fehlt in der Auswertung. Ob die Auswertung die Abhebeanimation verdeckt, ist im Fenster nicht geprüft.

### Leistung
- D6: Nach dem Laden friert das Spiel ein: etwa 2 s beim Instanzieren und 3,5–4,4 s in `homebase_screen._ready`. Dafür einen eigenen Leistungs-Task anlegen.
- HB4: Bei eingeschalteten Hinweisen rechnet der Code weiter alle 0,5 s.

### Älter, niedrige Priorität
- KE5-Rest, HU5 (tote Kontextfelder im Controller).
- SP3: nur nachgebaut geprüft; eine unlesbare Malus-Datei sperrt bis zum Neustart. SP6 und SP8 bleiben liegen.
- Wanduhr-Grenzen in `gefechts_save_fortsetzen`. Die Checkpoint-Speicher-Sperren zeigen noch den allgemeinen Satz.
- Vorbestehend rot: `review_r02_map_selection` 17/6, `air_support_laser` (hängt). Dazu die Anflugprüfer `air_arrival_circle` 158/8, `air_defense_approach_landing` 14/12 und `approach_profile_flow` 22/5, alle wegen L2.

### Vorgemerkt, erst nach dem Playtest des Nutzers
- Missionscontroller, Schritt 2 (Abläufe aufteilen): `docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_ABLAEUFE_VORMERKUNG_2026_12_05.md`.

## 4. Hinweise für den Nutzer
- Im Hauptcheckout ist `.godot/imported` leer. Vor dem Playtest einmal den Godot-Editor in `C:\dev\SternenBuergerchen` öffnen und den Import abwarten, sonst sind Böden weiß und pink und Gebäude fehlen.
- `E:\sb-verify-tote-raeume` ist ein altes Prüfprofil, das löschen darf nur der Nutzer selbst (das Löschen wurde bei der Sitzung blockiert).
- Playtest-Liste: `docs/tasks/BLOCK1_SPIELBARKEIT_2026_12_05.md` und `docs/tasks/USABILITY_DURCHGANG_KAMPAGNE_M1_2026_12_05.md` (Abschnitt „Beibehalten“ plus die erledigten Pakete A–E).
