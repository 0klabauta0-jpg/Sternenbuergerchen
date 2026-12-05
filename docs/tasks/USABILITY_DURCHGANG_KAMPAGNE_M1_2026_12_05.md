# Usability-Durchgang Kampagne, Mission 1: Befunde und Pakete (2026-12-05)

Sammel-Task aus einem Usability-Durchgang im echten Spielfenster. Diese Datei beschreibt Befunde und gewünschtes Verhalten. Sie enthält keinen Code; die Umsetzung macht ein anderer Chat. Jedes Paket, das Code ändert, bekommt dort seine eigene Task-Datei.

## Ziel / Problem
Mission 1 der Einführungskampagne lässt sich durchspielen. An sechs Stellen bleibt ein neuer Spieler aber vermutlich hängen, weil Hinweistext und tatsächlicher Ablauf nicht zusammenpassen. Dazu kommen Entwicklertexte an der Spieleroberfläche, schwer lesbare Stellen und Funktionen, die man erwartet und nicht findet.

## Grundlage und Evidenz
- Ein Durchlauf am 05.12.2026, Fenster 1920×1080, Stand `2d465ecc3`: Hauptmenü, Einstellungen, neue Kampagne, Basis, Ausrüsten, Tanken, Flug, Einsatz „Satellitenbergung“, Rückflug, Polisa, Hochladen.
- Das ist ein KI-Durchlauf, kein Nutzertest. Befunde ohne Zusatz sind `beobachtet`. Ursachen sind `heuristische Hypothese`, soweit nicht `aus Code ableitbar` dabeisteht.
- Gegenprüfung gegen `main` (`a672a3974`): Zwischen gespieltem Stand und `main` liegt keine Änderung an `data/campaign_hint_arrows.json`, `scripts/meta/campaign_tutorial_presenter.gd`, `scripts/ui/campaign_hint_arrow.gd` oder den unten genannten UI-Skripten. Die zitierten Texte stehen im aktuellen Stand an den genannten Fundstellen.
- Schriftgrößen sind aus Bildschirmfotos geschätzt, nicht gemessen.

## Zustandsbesitz
Unverändert. Alle Pakete betreffen Hinweisdaten, Beschriftungen, Platzierung und Rückmeldung. Gameplay-Wahrheit bleibt bei `SimulationRoot`, Kampagnen- und Versorgungszustand. Wo ein Paket eine neue Spielerhandlung braucht (Volltanken, Zeitbeschleunigung, Einsatzauswertung), ist das als eigener Task vorgemerkt und hier kein Umfang.

## Umfang

### Paket A: Hänger in der Einführung (zuerst)

| Nr. | Befund | Fundstelle | Gewünschtes Verhalten |
|---|---|---|---|
| A1 | „Hier Schiff auftanken“ bleibt nach dem Tanken (60→70) stehen. Der Schritt endet erst bei vollem Tank, das steht nirgends. Vier Klicks nötig, der Auftrag braucht 24 Sprit. | `data/campaign_hint_arrows.json`, `refuel_ship` (1040), `m2_refuel`, `m3_refuel`: `done_when: fuel_full` (`aus Code ableitbar`) | Der Text nennt das Ziel („Volltanken, noch 30“), oder der Schritt endet, sobald der Sprit für Hin- und Rückweg reicht. |
| A2 | Der Statustext unter dem Tankknopf lässt das Fenster wachsen; der Knopf rutscht unter dem Mauszeiger weg. Texte: „Betankung bestaetigt“, „Gesperrt: Nur 0.0 Treibstoff bis zum vollen Tank möglich“, Umbruch mitten im Wort. | `scripts/core/singleplayer_supply_state.gd`, `scripts/meta/singleplayer_services_presenter.gd` | Feste Höhe für die Statuszeile. Bei vollem Tank: „Tank ist voll.“ |
| A3 | Nach einem zweiten Rechtsklick im Einsatz war „Ausführen (G)“ grau, Taste G wirkungslos, keine Meldung. Der Hinweis zeigte weiter auf den Knopf. Erst ein neuer Rechtsklick löste es. | Ursache offen (Hypothese: ungültiges Gelände) | Ein abgelehnter Wegpunkt meldet den Grund am Mauszeiger. Der letzte gültige Wegpunkt bleibt bestehen. Erst nachstellen, dann beheben. |
| A4 | Nach dem Abheben vom Einsatzort ist auf der Sternkarte noch „Satellit“ gewählt. Der gelbe Hauptknopf „Anflug starten“ führt zurück zum Einsatzort. Der richtige Knopf „Start“ ist dunkel und erscheint erst nach Klick auf das Sechseck der Heimatbasis. Ein Klick auf das Namensschild „Heimatbasis“ wählte nichts. | `scripts/ui/star_map_screen.gd`; Hinweis `m1_fly_home` (1180) | Nach erledigtem Auftrag ist die Heimatbasis vorgewählt oder „Start“ der Hauptknopf. Namensschilder wählen den Ort wie das Symbol. |
| A5 | Polisa-Sprung: Der Hinweis sagt „Klicke Polisa an“. In der Ortsliste antwortet Polisa mit „Nur ansehen: Zuerst den zugehörigen Orbit erreichen“. Die Hinweiskarte verdeckt das Polisa-Schild auf der Karte. | `m1_polisa_jump` (1184); `scripts/ui/star_map_navigation_tree.gd` | Hinweistext nennt den Orbit („Klicke den Orbit von Eldaron an“), oder ein Klick auf Polisa wählt den zugehörigen Orbit als Ziel. |
| A6 | Landung auf Polisa braucht zwei Schritte (Zone wählen, dann „Landen“). Der Hinweis springt direkt zu „Verwaltung öffnen“. Beim ersten Versuch erschien nach dem Klick auf den Landeplatz 26 s lang kein „Landen“-Knopf. | Hinweisschritt nach `m1_polisa_approach` (1185) | Eigener Hinweisschritt für Zone und „Landen“. Nachstellen, wann der Knopf ausbleibt. |
| A7 | Die Verwaltung zeigt nur „Serviceschiff auswählen“. Das einzige Schiff muss erst im Aufklappfeld gewählt werden und heißt dort „Dropship 1“, sonst „Entermesser 1“. Vor der Wahl steht „Tank: 0.00 / 100.00“. | `scripts/ui/polisa_station_screen.gd`, `scripts/meta/singleplayer_services_presenter.gd`; gleiches Muster im RRR-Service der Basis | Gibt es genau ein Schiff, ist es vorgewählt. Überall derselbe Schiffsname. |
| A8 | Schritt 24/24 packt vier Handlungen in einen Absatz; Titel „Verwaltung öffnen: hier laden Datenaufträge hoch“. | `data/campaign_hint_arrows.json`, Upload-Schritt | Je Handlung ein Schritt: Person absetzen, Verwaltung, zum Terminal schicken, hochladen. |
| A9 | Nach dem Hochladen erscheint sofort „Mission 2 · Schritt 1/17: Hier den Auftrag annehmen“. Auf der Station gibt es kein Ziel für „hier“; die Karte hat keinen Pfeil. | `m2_accept` (2010): alle Ziele liegen in der Basis (`aus Code ableitbar`) | Auf der Station zuerst ein Schritt „Zurück zur Heimatbasis“, oder der Hinweis wartet bis zur Landung. |

### Paket B: Hinweiskarte und widersprüchliche Anweisungen

| Nr. | Befund | Gewünschtes Verhalten |
|---|---|---|
| B1 | Die Hinweiskarte verdeckt wiederholt, worauf sie sich bezieht: Ziel/Etappe/Sprit der Route, das „Aschental“-Schild, die Auftragskarte „Daten gesichert“, die Kopfzeile mit der Einsatzzeit, die Statuszeilen im Flugdeck. Die Ausweichlogik in `campaign_tutorial_presenter._refresh_arrow_avoid` kennt nach [HINWEISKARTE_SCHRITTWECHSEL](HINWEISKARTE_SCHRITTWECHSEL_2026_12_05.md) Knöpfe; die verdeckten Stellen waren Beschriftungen und Infofelder (Hypothese). | Die Karte weicht auch Infofeldern und Kartenschildern des aktuellen Schritts aus, oder sie hat einen festen Platz mit Pfeil. |
| B2 | Die Karte wechselt je Schritt die Ecke und ist bei Vollbildfenstern (Leute & Material, RRR-Service) nicht zu sehen. | Fester Platz je Bildschirm; über Vollbildfenstern sichtbar. |
| B3 | Während „Ortskarte wird geladen“ und während der Landung zeigt die Karte einen schon erledigten Schritt. | Beim Laden „Bitte warten“ oder keine Karte. |
| B4 | Im Orbit drei Anweisungen zugleich: Banner („Orbit ansehen und Planeten anklicken – oder oben auf Automatisch“), Knöpfe „Automatik/Selbst fliegen“ unten, Meldung „öffnet sich bei Ankunft“, daneben der fertige Knopf „An Mondbasis landen“. | Eine Anweisung, die zum sichtbaren Knopf passt. Banner in `scripts/ui/star_map_screen.gd`. |
| B5 | Datenaufnahme: Auftragskarte sagt „Linksklick auf den Marker“, Hinweis sagt „Nehmen, dann klicken“. | Ein Weg, in beiden Texten gleich. |
| B6 | Abflug: Auftragskarte „es hebt dann ab“, Hinweis „hier abheben“, Knopf heißt „Rückzug“. | Knopf und Text sagen dasselbe Wort. |
| B7 | Flugdeck: Überschrift „Nicht bereit“ über drei grünen Zeilen und „Bereit zum Abheben in den Mondorbit“. | Überschrift folgt dem Gesamtzustand. `scripts/ui/components/ship_detail_panel.gd`, `scripts/meta/homebase_operations_presenter.gd`. |

### Paket C: Entwicklertexte, Begriffe, Schreibweise

| Nr. | Befund | Fundstelle |
|---|---|---|
| C1 | Auftragsdetails im Einsatz zeigen Rohtext: „Mission Team Ownership · Alpha: Host Peer 1 @ spawn_alpha“, „NAECHSTER SCHRITT: FT1 naeher ran“. | `scripts/mission/mission_team_chip_presenter.gd` |
| C2 | Tooltips: „Plan \| GO \| Execute the selected planned order. \| context gated“ und „NORMAL \| zuegig \| reduzierte Sicht \| Waffe gesen…“ (abgeschnitten). | `scripts/ui/mission_command_hierarchy_contract.gd` |
| C3 | Hilfetexte der Einstellungen sind englisch und für Entwickler geschrieben („Collects UI-facing gameplay options … runtime systems still own truth“). Widerspricht `contextual_help_popup_ux_contract.md`, Qualitätsregeln. | `data/contextual_help_catalog.json` |
| C4 | Protokoll zeigt schon vor der Landung und den ganzen Einsatz über „FT1 Kontaktdruck: Position korrigieren“, auch später auf der Station. | `scripts/ui/tactical_hud_language_presenter.gd` |
| C5 | Mehrere Wörter für dasselbe: Trupp / FT1 / Fireteam / Operatoren; Truppschiff / Dropship / Entermesser; Credits / Cr / Kredite; Halten / Verteidigen; Nehmen / Einnehmen; „GO“ / „Ausführen“; Kompass NW/NE/SW/SE. | HUD, Befehlsband, Rechtsklickmenü, Sternkarte |
| C6 | Umschrift statt Umlaut: „bestaetigt“, „Ausruestung angelegt“, „Hauptmenue“. Dezimalpunkt („10.0“) neben Komma („0,5 kg“). Zeitstempel im Spielmenü in UTC. | `singleplayer_supply_state.gd`, `save_lock.gd`, `world_pause_runtime.gd`, `meta_layer_flow.gd` |
| C7 | Sichtbar unfertige Texte im Hauptmenü: „Kommt noch…“, „vorgemerkt, derzeit nicht bedienbar“, „Host/Join-Lobby für Testteams“, „Defaults“, „Basisstand“. | `scripts/ui/main_menu_screen.gd` |

Gewünscht: ein Begriff je Sache, deutsche Spielertexte mit Umlauten, keine internen Bezeichner an der Oberfläche.

### Paket D: Fenster und Lesbarkeit

| Nr. | Befund | Gewünschtes Verhalten |
|---|---|---|
| D1 | Hauptmenü: Der Beschreibungstext beim Überfahren liegt über den nächsten Einträgen (Kampagne verdeckt „Freies Spiel“ und „Gefecht“). Ein Untermenü verschiebt das ganze Menü. Das „?“ oben rechts reagiert nicht. | Beschreibung in einem festen Feld neben oder unter dem Menü. |
| D2 | Dialog „Kampagne ersetzen?“: Titel außerhalb des Felds und kontrastarm; es steht nicht da, was verloren geht; der Fokus liegt auf dem zerstörenden Knopf. | Titel im Feld, Folge im Klartext, Fokus auf „Abbrechen“. |
| D3 | Einstellungen: Aufklappfelder ohne Beschriftung („Bekanntes Terrain“), „Fenster“ und „Vollbild“ doppelt, „Anwenden“ kleiner als die anderen Knöpfe, Tastenliste nur lesbar und mit Kürzeln („MMB ziehen“, „LOS: L“), Hilfetext etwa 12–13 px. | Beschriftung je Feld; Mindestgröße 13 px nach `ui_native_design_contract.md`. |
| D4 | Einsatz: Figuren etwa 10–12 px hoch, Weltbeschriftung etwa 6–8 px. Fünf Rasten am Mausrad ändern den Zoom um etwa 7 %. | Weiterer Zoombereich oder größere Beschriftung. Erst messen. |
| D5 | Die Kamera folgt dem Trupp nicht; beim Rückweg läuft er aus dem Bild. Der Randzeiger nennt „FT1 · 6308 m“ für wenige Schritte Fußweg; der Wert stieg beim Annähern an das Schiff. | Entfernung prüfen. Randzeiger auch für das Auftragsziel. |
| D6 | Ladebildschirm schwarz mit anderer Schrift, Anzeige bleibt bei „0 %“, das Fenster reagiert 15–20 s nicht. | Ladebild im Stil des Spiels, Fortschritt sichtbar. |
| D7 | RRR-Service grün auf dunkelgrün, weicht von der Petrol-Palette ab. Sternkarte in zwei Aufbauten (Basis: Feld rechts; Flug: Feld unten), der untere Bereich springt je nach Auswahl. | Ein Aufbau. |
| D8 | Porträts von Anja Voss und Tomas Ibarra sind in den Basislisten gleich; im Einsatz hat Tomas ein eigenes. Ortssymbole der Sternkarte ohne Legende oder Hovertext. | Eigene Porträts; Legende oder Tooltip. |
| D9 | Statuszeilen veralten: „Anja Voss geht zum Datenterminal“ steht noch da, als „Besatzung am Datenterminal“ gilt. Das Vorschaubild unten links auf der Sternkarte bleibt bei „Aschental“. | Zeile folgt dem Zustand. |

### Paket E: Rückmeldung und Rahmen

| Nr. | Befund |
|---|---|
| E1 | Kein Auftragsabschluss: Die Belohnung erscheint nur als Zahl in der Kopfzeile (420→570), dazu die Kleinzeile „Auftrag abgeschlossen“. Keine Auswertung, kein Fortschritt der Leute. Die wachsende Mannschaft ist am Ende von Mission 1 nicht spürbar. |
| E2 | Kein Einstieg in Rolle und Welt beim Kampagnenstart. Beide Leute stehen sofort auf „Schläft“. |
| E3 | „Einsatzzeit“ zählt unerklärt herunter, auch auf der Station. |
| E4 | Der Stationsbesuch läuft im Einsatz-HUD: „Einsatzziel sichern“, Feuerregel „Feuer frei“, Kampfbefehle, Brotkrume „Einsatz › Einsatzziel“. |
| E5 | Abheben, Sprung und Rückkehr schneiden ohne Übergang um. |
| E6 | „Gespeichert. Munition knapp: 1 Fach leer.“ erscheint erst nach dem Abheben und liegt über dem Knopf „An Mondbasis landen“. Munition wird vorher nie erklärt. |
| E7 | Das Spielmenü (Esc) sagt „Einsätze laufen weiter“; die Pause ist im Einsatz nur ein kleines Feld „PAUSE“. Die gute Hilfeseite „Kartensteuerung“ ist nur über Esc erreichbar. |

E1 bis E5 sind Gestaltungsentscheidungen. Sie brauchen je einen eigenen Task mit Entscheidung des Nutzers und sind hier nur vorgemerkt.

### Paket F: Erwartete Funktionen (Vormerkung, kein Umfang)
- Einsatz: Zeitbeschleunigung für lange Wege, „Kamera zum Trupp“, Wegpunkte anhängen statt ersetzen, Hilfe-Knopf im HUD.
- Basis und Karte: „Volltanken“, Inhalte für die Smart-Mobile-Reiter „Börse“, „Nachrichten“, „Hilfe“.
- Einstellungen: Tasten umbelegen, Schrift- und UI-Größe, Sprache, Farbschwäche, Schwierigkeit.
- Speichern: benannte Speicherplätze (offen, eigener Auftrag).
  - [x] „Speichern“ im Hauptmenü war ein toter Eintrag (immer gesperrt, ohne Aktion) und ist entfernt; der Bereich heißt jetzt „Laden“, gespeichert wird weiter im Spiel über Esc (05.12.2026, `campaign_menu_start_test`).
- Gefecht: Kartenvorschau, Angaben zu Größe und Gegnern, ausdrücklicher Startknopf.

## Nicht-Ziele
- Kein Umbau von Simulation, Speichern oder Missionsablauf.
- Keine neue Platzierungslogik ohne eigenen Task (B1, B2).
- Paket F und E1 bis E5 werden nicht in diesem Task umgesetzt.
- Nicht geprüft und daher nicht Teil: Kampf mit Gegnern, Verwundung und Respawn, Missionen 2 bis 5, Gefecht im Spiel, Freies Spiel, Editor, Mehrspieler, Bauen und Werkstatt, Handel, andere Auflösungen, Controller.

## Beibehalten
Diese Stellen wirkten klar und sollen durch die Pakete nicht leiden: Auftragskarte im Smart Mobile („Sprit hin und zurück 24 von 60“), Trefferchance beim Ausrüsten, Flugdeck-Zeilen mit Sperrgrund, Routenlinie mit Reichweitenring, Raumbeschriftung der Station, Hilfeseite „Kartensteuerung“, Basisübersicht mit Kopfzeile.

## Relevante Contracts / Dokumente
- `docs/dev/campaign_introduction_contract.md`
- `docs/dev/contextual_help_popup_ux_contract.md`
- `docs/dev/ui_native_design_contract.md`
- `docs/dev/world_pause_contract.md`
- [HINWEISKARTE_SCHRITTWECHSEL_2026_12_05.md](HINWEISKARTE_SCHRITTWECHSEL_2026_12_05.md), [BLOCK1_SPIELBARKEIT_2026_12_05.md](BLOCK1_SPIELBARKEIT_2026_12_05.md)
- `docs/User-Handbuch.md` (Stand 06.05.2026, weicht vom Spiel ab: FOB, englische Befehlsnamen)

## Akzeptanzkriterien
- Paket A: Jeder Hinweisschritt von Mission 1 nennt die Bedingung, mit der er endet, und zeigt auf ein Ziel, das im aktuellen Bildschirm vorhanden ist. Der Tankschritt endet nachvollziehbar. Rückflug und Polisa-Weg gehen ohne Probieren.
- Paket B: Im geführten Durchlauf verdeckt die Hinweiskarte weder Knöpfe noch die Infofelder des aktuellen Schritts. Je Bildschirm gilt eine Anweisung.
- Paket C: Keine englischen oder internen Texte in Tooltips, Auftragsdetails und Einstellungshilfe. Ein Begriff je Sache; die Liste aus C5 ist entschieden und im Vertrag festgehalten.
- Paket D: Die genannten Fenster sind in 1280×720 und 1920×1080 im Bild belegt; Text mindestens 13 px.
- Jede Behebung: kurzer Prüfer erst rot, dann grün. Bestehende Bedienung bleibt durch die vorhandenen Prüfer abgesichert.

## Betroffene Dateien
Voraussichtlich, je nach Paket:
- `data/campaign_hint_arrows.json`, `scripts/meta/campaign_hint_arrows.gd`, `scripts/meta/campaign_tutorial_presenter.gd`, `scripts/ui/campaign_hint_arrow.gd`
- `scripts/ui/star_map_screen.gd`, `scripts/ui/star_map_navigation_tree.gd`
- `scripts/ui/polisa_station_screen.gd`, `scripts/meta/singleplayer_services_presenter.gd`, `scripts/core/singleplayer_supply_state.gd`
- `scripts/ui/components/ship_detail_panel.gd`, `scripts/meta/homebase_operations_presenter.gd`
- `scripts/mission/mission_team_chip_presenter.gd`, `scripts/ui/mission_command_hierarchy_contract.gd`, `scripts/ui/tactical_hud_language_presenter.gd`, `scripts/ui/mission_a5_hud_layout.gd`
- `data/contextual_help_catalog.json`, `scripts/ui/main_menu_screen.gd`

## Lokale Prüfung
- In diesem Task: keine Prüfer gelaufen; es wurde kein Code geändert.
- Für die Umsetzung als Nachbarn: `campaign_hint_arrows_flow_verifier`, `guided_campaign_c_probe`, `polisa_verwaltung_verifier`, `campaign_intro_loop_smoke`.
- Bildbelege ohne `--headless` in 1280×720 und 1920×1080 für Paket B und D.
- Danach ein Playtest von Hand mit einer neuen Kampagne. Erst der zeigt, ob ein Mensch die Stellen versteht.

## Risiken / offene Punkte
- A3 und A6 sind je einmal aufgetreten und nicht nachgestellt.
- Der Durchlauf lief mit Maus und Tastatur in einer Auflösung. Verständnis und Spielspaß belegt er nicht.
- Im Hauptcheckout war `.godot/imported` am 05.12. leer; das Spiel startete dort mit 303 Ladefehlern. Der Durchlauf lief deshalb aus einem Worktree mit vollständigem Importcache.
- Textänderungen an Hinweisen können Prüfer brechen, die Texte wörtlich vergleichen.
- C5 braucht eine Entscheidung des Nutzers, welche Wörter gelten.
