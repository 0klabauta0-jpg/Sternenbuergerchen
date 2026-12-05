# Rote Prüfbereiche: Lobby mit drei Spielern und Landeprüfung (2026-12-05)

## Ziel / Problem
Auf `main` (`a672a3974`/`ff7699dbe`) stehen zwei Prüfbereiche rot:
1. `task_1104_product_lobby_multi_client_parallel_interaction_playtest` 14/17.
2. Die Landeprüfung „Die gesamte Schiffsfläche muss frei, eben und tragfähig sein“ lässt `air_arrival_circle_verifier` (158/8),
   `air_defense_approach_landing_verifier` (14/12) und `approach_profile_flow_verifier` (22/5) scheitern.

Zu klären war je Bereich: Liegt ein Spielfehler vor, oder ist der Prüfer veraltet?

## Ursache

### 1. Lobby mit drei Spielern: veralteter Prüfer, kein Spielfehler
Der Fehler hängt nicht an `bee22e7ff` oder `f960686a7`. Der Prüfer ist seit dem 13./14.11.2026 rot. Das zeigt die Codegeschichte.
Ein Lauf auf einem Altstand fand nicht statt, er hätte einen vollständigen Importlauf gebraucht. Zwei Vertragsänderungen
sind die Ursache:
- **Gemeinsame Teamsteuerung** (Userbestätigung 13.11., `docs/tasks/SHARED_TEAM_MULTIMAP_2026_11_13.md`,
  `docs/dev/multiplayer_session_lobby.md` Abschnitt „Gemeinsame Teamsteuerung“, Code `affc40ebc`): Im Koop teilt die Lobby
  die Fireteams des Hosts nicht mehr exklusiv auf. Jeder aktive Spieler erhält `blue` und `gold`, zusätzliche Spieler werden nicht automatisch
  Zuschauer. Der Prüfer erwartete die alte Verteilung: Host eine Fireteam, Client eine, dritter Spieler Zuschauer. Daraus
  folgten 7 rote Zeilen, und weil Host und Client dieselbe erste Fireteam `blue` bekamen, kippten auch die Interaktionszeilen.
- **Nur gebundene Interaktionen** (`8252e85ef`/`affc40ebc`, abgesichert in `astra_network_fixes_20261113`): Der Host nimmt
  nur Interaktionen an, die das Szenario bindet (`mission_network_interaction_authority.gd`, `interaction_unknown`). Der Prüfer
  erfindet `station_computer_alpha` und `cargo_landing_hold`. Die Standardkarte der Lobby (`Ground_Mission01_32x32`) bindet
  gar keine Interaktion. Der parallele Interaktionsteil ist daher mit der Produktlobby nicht mehr ausführbar.

### 2. Landeprüfung: Prüfer setzen ungültige Landepunkte, kein Spielfehler an den vorgesehenen Landeplätzen
Am 03.12. hat `749411f45` (Freie Feldlandungen auf Spielmaß) den echten Rumpf im Feldmaßstab eingeführt. Er belegt auf GM02
247 Hexfelder (an einem Deck 195) und braucht zusätzlich einen Ausstieg. Das Gelände um die Prüfpunkte hat sich in den
Kartencommits vom 03./04.12. nicht verändert, gemessen an den Kacheln um (90, 85) vor und nach `559817af7`, `2c65a79bd` und `4ed2b92ce`.
Messung mit einer Wegwerfsonde über den echten Missionscontroller (`_validate_ground_ship_pose`, Anflug NW):

| Punkt auf GM02 | blockierte Rumpfzellen | landbar |
|---|---|---|
| Marker `spawn_alpha` / `ship_return` (16, 104) | 65 / 247 (Objekthöhe 3) | nein |
| Prüfpunkt „neben der Batterie“ (90, 85) | 101 / 247 | nein |
| Deck `gm02_pad_alpha` „LZ · ALPHA“ | 0 / 195 | ja |
| Deck `gm02_pad_bravo` „LZ · BRAVO“ | 0 / 195 | ja |
| Deck `shady_lab_pad` | 0 / 195 | ja |
| Deck `relay_ridge_pad` | 0 / 195 | ja |

Ein Spieler landet auf allen vorgesehenen Landedecks. Die Prüfer zielen dagegen auf Punkte aus der Zeit vor dem Spielmaß.
Folge für die Flugabwehrprüfer: In einer Kartenstichprobe (jede dritte Zelle) sind auf GM02 nur 13 freie Punkte landbar. Keiner
davon und keines der Decks liegt so, dass die Batterie „Hagel“ den Anflug abbricht. Die Decks erhalten je nach Anflugrichtung
höchstens 0–1 Treffer. Das Szenario „Anflug neben der Batterie wird abgebrochen, aggressiv landet trotz Treffern“ lässt sich auf
GM02 mit gültiger Landefläche derzeit nicht herstellen.

`campaign_intro_loop_smoke` (115/1) und `playtest_20261109_singleplayer_loop_smoke` (43/1) haben laut
`SAMMELLAUF_ROTE_PRUEFER_2026_12_05.md` andere Restursachen: Versorgungsfläche bzw. Halten an `ship_return`. Sie wurden
hier nicht erneut gelaufen, `campaign_intro_loop_smoke` lief zeitgleich in einer anderen Sitzung. `review_r02_map_selection` wurde nicht untersucht, kein
Hinweis auf dieselbe Ursache.

## Zustandsbesitz
Unverändert. Keine Änderung am Spielcode. Teamzuordnung bleibt bei `MultiplayerSession`, Interaktionsbindung beim Host
(`mission_network_interaction_authority.gd`), die Landeprüfung beim Missionscontroller und `field_landing_contract.gd`.

## Umfang
- `task_1104_product_lobby_multi_client_parallel_interaction_playtest.gd`: Erwartungen auf die gemeinsame Teamsteuerung
  umgestellt. Alle drei Koop-Spieler steuern `blue`+`gold`, es entstehen keine zusätzlichen Fireteams, der dritte Peer ist
  Mitspieler (`commander`). In Versus teilt ein weiterer Bravo-Spieler `red`. Nach einem Disconnect vor dem Start behält der
  verbleibende Peer die gemeinsamen Fireteams. Für die parallele Interaktion nimmt der Host `blue` und der Client `gold`. Der frühere
  Zuschauerbefehl wird zum Mitspielerbefehl, der an derselben Reservierung abprallt. Meldet der Host `interaction_unknown`,
  endet der Interaktionsteil mit genau einer klar benannten roten Zeile statt zehn Folgefehlern.
- Landeprüfung: keine Codeänderung. Befund und Vorschlag siehe unten.

## Nicht-Ziele
Kein Umbau der Lobby oder des Szenariotransfers. Keine Kartenänderung an GM02. Keine Lockerung der Rumpfprüfung.

## Akzeptanz
- Lobby-Prüfer: Teamzuordnung und Zuordnungsvertrag grün. Einzige rote Zeile ist die fehlende gebundene Interaktion der
  Lobby-Standardkarte.
- Landeprüfung: Messung belegt, dass alle vier GM02-Decks landbar sind und nur die Prüferpunkte scheitern.

## Prüfung (headless, Wegwerfprofil, eigener Importcache im Worktree)
| Prüfer | vorher | nachher |
|---|---|---|
| `task_1104_product_lobby_multi_client_parallel_interaction_playtest` | 14/17 | 18/1 (Rest: Folgeaufgabe L1) |
| `air_arrival_circle_verifier` | 158/8 | unverändert (Folgeaufgabe L2) |
| `air_defense_approach_landing_verifier` | 14/12 | unverändert (Folgeaufgabe L2) |
| `approach_profile_flow_verifier` | 22/5 laut Auftrag | nicht neu gelaufen, gleiche Ursache (feste Punkte um `spawn_alpha`) |

## Folgeaufgaben / Vorschläge
- **L1 Lobby-Interaktionsplaytest:** Der parallele Interaktionsteil braucht ein Lobby-Szenario mit zwei gebundenen
  Interaktionen ohne Vorbedingung. Ein Versuch mit `station_outpost_192x192` über `map_path` startete die Mission bei den
  Clients nicht. Vorschlag: eine kleine Mehrspieler-Testkarte mit Szenario und zwei Bindungen über den vorhandenen
  Szenarioweg der Lobby (`scenario_file_path` im Manifest), dann die echten IDs im Prüfer verwenden.
- **L2 Flugabwehr-Landeprüfer:** Die Prüfer brauchen eine landbare Stelle in Reichweite der Batterie. Entscheidung nötig:
  (a) Spielinhalt: auf GM02 am Relaisgrat ein Landedeck oder eine freie Fläche in Reichweite des „Hagel“ anlegen, damit
  Flugabwehr beim Landen überhaupt spielwirksam wird, oder (b) nur Prüfer: eigene kleine Prüfkarte mit freier Fläche
  neben einer Batterie. Ruhige Landepunkte in den Prüfern auf `gm02_pad_alpha` (westliches Deck) umstellen.
- **L3 Bedienung (klein, Spielerwirkung):** In der Kampagne prüft der Klick auf eine freie Landezone nur sieben Zellen
  (`FIELD_LANDING.validate`), der Anflug dann den ganzen Rumpf. Ein Spieler kann also eine Landezone setzen, deren Anflug
  danach mit „Die gesamte Schiffsfläche muss frei, eben und tragfähig sein“ abbricht. Vorschlag: beim Setzen im Feldmaßstab
  `_validate_ground_ship_pose` mitprüfen und sofort melden.

## Risiken / offene Punkte
- Ob der Lobby-Prüfer vor dem 13.11. grün war, ist per Codegeschichte belegt (TASK_1148 nennt 31/31), nicht per Lauf.
- Die Prüfer zur Flugabwehr bleiben rot, bis L2 entschieden ist. (Erledigt mit L2, siehe unten.)

## L2: zwei Landestellen in Hagel-Reichweite auf GM02 Relaisgrat (umgesetzt 2026-12-05)

### Ziel und Entscheidung
Entscheidung des Nutzers über den Dirigenten (Variante A): Deko, Felsen und Höhen in der Luftabwehr-Ecke dürfen weichen,
die Batterie darf ein Stück wandern. Zwei landbare Stellen in Reichweite der Flugabwehrbatterie „Hagel“:
- **Stelle 1 „Freifeld vor Hagel“** (`gm02_hagel_offen`, Zelle (96,83), Ebene 2): offen, 13 Felder vor Hagel.
- **Stelle 2 „Senke hinter dem Felskamm“** (`gm02_hagel_gedeckt`, Zelle (108,99), Ebene 0): 16 Felder von Hagel,
  hinter einem neuen Felskamm (Ebene 4) am Südrand des Plateaus.

### Umsetzung (nur Generator, Karte daraus erzeugt)
`python tools/build_ground_mission02.py --landing-sites` (idempotent, Stand in `place_world.landing_sites`):
Hagel rückt um (16,-1) Zellen auf das Plateau (Zellen mit Höhe und Fläche wandern mit), 16 Deko-Props (Kisten, Fässer,
Container, Strom) ziehen auf die nächste freie gleich hohe Zelle, die Lichtungen werden eingeebnet und von Felsen befreit,
15 Zellen Felskamm entstehen, die Flugabwehr-Marker wandern mit Hagel. Straßen, Rampen, Decks und Einsatzziele bleiben.
Die Stellen stehen in `place_presentation.air_defense_landing_sites` (id, name, cell, center, level).

### Ehrlicher Mechanik-Befund
- „Deckung im Normalflug“ ist heute **keine Spielregel**: Pfad „normal“ rechnet keine Sichtlinie. Gelände verdeckt nur
  im Tiefflug (Pfad „tief“, `terrain_masking`). Stelle 2 ist für den Tiefflug zu 90 % des Rumpfs verdeckt, Stelle 1 gar nicht.
- Der Unterschied im Normalflug kommt vor allem von Entfernung und Anflugrichtung und vom Würfel (Seed = Schiff + Landepunkt).
  Die Hagel-Flak allein schadet einer Cutlass kaum (Schilde); Abbrüche erzeugen fast nur die Donnerkeil-Raketen.
- Feste Seeds (Würfel, kein Ort-Gesetz): craft_a über die Batterie (SE) in Stelle 1 normal → „Anflug abgebrochen,
  Rumpf 30 %“; Stelle 2 normal landet für craft_a und craft_b aus allen vier Richtungen; craft_a aggressiv aus NW in
  Stelle 2 → 7 Treffer, Rumpf 99 %, Landung.
- Eine Regel „Gelände deckt auch im Normalflug, Hagel-Flak spürbar“ wäre eine eigene Aufgabe (Kampfcode/Balance).

### Akzeptanz L2
- Beide Stellen tragen den Feldmaßstabs-Rumpf: Rumpf-Box ±8,0 × ±7,8 plus ein Ring (385 Zellen) eben, frei, begehbar;
  echte Controller-Sonde: alle vier Anflüge gültig, Ausstieg gültig.
- Beide in Hagel-Waffenreichweite (16), beide zu Fuß vom West-Deck `gm02_pad_alpha` erreichbar.
- Tiefflug-Sichtlinie: Stelle 1 ganz offen, Stelle 2 Mitte und ≥ 50 % verdeckt.
- Prüfer nutzen feste Seeds und lesen die Stellen und Decks aus der Karte (`scripts/tests/gm02_landing_points.gd`);
  ruhige Landungen auf `gm02_pad_alpha`.

### Prüfung L2 (headless; Importdaten über die geliehene Junction)
| Prüfer | vorher | nachher |
|---|---|---|
| `gm02_flak_landing_sites_verifier` (neu, statisch, 1 s) | – | 13/0 |
| `air_defense_approach_landing_verifier` | 14/12 | 26/0 (14 s) |
| `approach_profile_flow_verifier` | 22/5 | 40/0 (41 s) |
| `air_arrival_circle_verifier` | 152/8, Zeitlimit | 160/0 bis Teil 2b; Teil 3 (Kampagne Satellitenkarte) läuft wie vorher über 280 s |
| `air_defense_approach_plan_verifier` | 55/1 | 56/0 |
| `approach_profile_rules_verifier` | 73/7 | 76/4 (Rest: (a) feste Prüfsummen „GM02 corner“, schon vorher rot) |

Prüferänderungen: `approach_profile_flow` sucht Unfall-Landepunkte über die ganze Karte, nächstgelegene zuerst, und prüft
dort den echten Rumpf (`_validate_ground_ship_pose`). Ein Punkt auf einem Deck landet auf der Deckmitte, also ein Seed je
Deck. Bei Pilotenwert 0,5 liegt die Unfallchance bei 6,25 %. Der einzige Rumpfplatz mit Steilflug-Unfall-Seed ist Stelle 1,
deshalb läuft steil ohne Flugabwehrfahrzeuge. „Hot tief“ prüft jetzt, dass die Flak auf freiem Feld trifft. Ob danach
abgebrochen wird, entscheidet der Würfel. (b2) in `approach_profile_rules` zeigt die Gelände-Deckung jetzt an Stelle 2 im SE-Anflug.

Bildbeleg: `gm02_flak_landestellen.png` (Spielkamera, 1920 × 1080, Belegmarken: Rumpfflächen, Hagel-Reichweite) über
`scripts/tests/gm02_flak_landing_sites_capture_probe.gd`.

### Risiken / offene Punkte L2
- Die Straße zum alten Hagel-Platz endet jetzt in Stelle 1 (befahrbare Fläche, keine Landesperre).
- Umgebungsfehler im Worktree (fehlende ungetrackte `.import`-Dateien und Texturen) erzeugen `SCRIPT ERROR`-Zeilen und
  rote Modell-/Bodenprüfungen in `ground_mission02_relay_ridge_verifier` und `task_413_…`; identisch auf der alten Karte.
