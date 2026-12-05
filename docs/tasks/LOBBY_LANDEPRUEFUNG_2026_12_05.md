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
- Die Prüfer zur Flugabwehr bleiben rot, bis L2 entschieden ist.
