# RF N1 + N3: Produktkarten im Multiplayer und Kartenidentitaets-Cache (2026-11-30)

Branch `task/rf-n1-mpkarten-20261130` (Basis 5cf155cba). Auftrag: `docs/tasks/REVIEWFIXES_AUFTRAG_2026_11_30.md`, Abschnitte 4, N1, N3.

## Ziel / Problem
- N1: `ProductiveGroundMaps.SELECTABLE` bietet sechs Karten an. Satellit, Handel und Windbruch (je ca. 25 MB) waren im Multiplayer nicht nutzbar.
- N3: Jede Lobbyaenderung (Name, Team, Port) las und parste die gewaehlte Karte komplett neu.

## Ursache
- N1: `verify_manifest` wendete die Transfergrenze `MAX_MAP_BYTES` (4 MiB) schon auf den Identitaetsnachweis installierter Karten an (`map_size_invalid`). Folgen: `build_manifest_for_map` ungueltig, `set_host_map_manifest` verwirft das Manifest, `_create_multiplayer_runtime_context` liefert `{}` ("Legacy ohne Manifest"), `MultiplayerWorldRuntime.start_world` lehnt ab, `open_location` meldet `invalid_map_manifest`, Clients bekommen `invalid_manifest`.
- Produktiver Aufrufer: `multiplayer_lobby_screen.gd::_launch_mission` ruft `start_world` per String-Call; Host nimmt `lobby_setup.map_path`, Client `map_transfer.local_path`. `open_multiplayer_location` -> `open_location`.
- N3: `_on_lobby_setup_changed` -> `_apply_selected_map_manifest` -> `build_manifest_for_map` (Lesen, Terrainparse, SHA-256) bei jedem Tastendruck.

## Umfang
- `MultiplayerMapManifest.verify_identity` (Deckel `MAX_PRODUCT_MAP_BYTES` 64 MiB) fuer `build_manifest_for_map`, `check_local_map`, Session (5 Stellen) und World-Runtime. `verify_manifest` bleibt die strenge Transferpruefung (Prompt, `accept_download`, `validate_map_json_text`).
- Neuer Zustand `too_large_for_transfer` (kein Prompt, `can_start_client=false`) fuer fehlende oder abweichende Karten ueber 4 MiB.
- N3: Identitaetskern-Cache je (Pfad, Aenderungszeit, Groesse), auch fuer die Szenariodatei; `author` wird frisch aufgesetzt; `force_fresh` bei Clientabgleich (`check_local_map`), Hoststart und `open_location`; `set_host_map_manifest` sendet bei gleichem Manifest keinen neuen Snapshot. Hash bleibt `sha256_text` (die Gleichheit mit `FileAccess.get_sha256` ist fuer alle sechs Karten belegt, aber nicht fuer beliebige Editorkarten mit CRLF/BOM).

## Nicht-Ziele
- Keine Anhebung der Download-Grenze, kein Download-RPC, kein Aendern von Zustimmung oder Inhaltspruefung.
- Legacy-Start mit leerem Kontext bei ungueltigem Manifest bleibt unveraendert (Befund: `can_start_mission` prueft das Manifest nicht; `request_start_mission` startet dann ohne Kontext, `start_world` lehnt ab, die Lobby zeigt "Kartenstart abgelehnt").

## Contracts
`docs/dev/multiplayer_editor_map_transfer_contract.md` (Abschnitt Identitaet vs. Annahme), `docs/dev/multiplayer_world_runtime_contract.md`.

## Akzeptanz
Alle sechs `SELECTABLE`: Host- und Client-Identitaet. Primaerer Start (Satellit) und zusaetzlicher Ort (Handel) ueber echte ENet-Sessions bis READY. Negativfaelle: fehlende Datei, abweichender Hash, zu grosse Downloadnutzlast ohne Schreiben nach `user://`, uebergross ohne lokale Datei. N3: 0 Terrain-Ladevorgaenge bei Name/Team/Port, 1 bei Kartenwechsel, neuer Hash bei veraenderter Kopie.

## Betroffene Dateien
`scripts/multiplayer/multiplayer_map_manifest.gd`, `multiplayer_session.gd`, `multiplayer_world_runtime.gd`; Tests `scripts/tests/review_n1_product_map_identity_verifier.gd`, `review_n3_manifest_identity_cache_verifier.gd`; Contract-Vermerk.

## Lokale Pruefung (Schlusszeilen)
Aufruf ueber die serielle Sperre (`run_godot.sh`, eigenes APPDATA-Profil; fuer Tests mit `review2_isolated_user_guard` zusaetzlich `SB_REVIEW2_USER_DIR` auf das Profil-user://).
- N1 vorher (frueher Teststand, ohne Fix): `REVIEW_N1_PRODUCT_MAP_IDENTITY passed=33 failed=16 dauer_ms=162039`. Rot: grosse Karten `valid=false`, Client erkennt Karte nicht, `too_large_for_transfer` fehlt, Mission startet nicht.
- N1 nachher: `REVIEW_N1_PRODUCT_MAP_IDENTITY passed=57 failed=0 dauer_ms=94918` (112 s mit Start; Lauf 102 s).
- N3 nachher: `REVIEW_N3_MANIFEST_CACHE passed=17 failed=0` (9 s). Vorher nicht rot gelaufen (Zaehler und `force_fresh` existierten nicht, Parsefehler).
- Regressionen nach N3: GM01 `7 passed, 0 failed` (1 s); `SHARED_TEAM_MULTIMAP passed=113 failed=0` (21 s); review7 Lobby `36/0` (13 s); review7 Session `36/0` (1 s); task_228 `27/0` (7 s).
- `multiplayer_runtime_context_verifier` scheitert vorbestehend, unabhaengig von diesem Fix: `host_ready` setzt nur einen Peer, `MIN_START_PLAYERS` ist 2, `request_start_mission` kann nicht starten (Lauf bis Timeout 1200 s). Nicht angefasst.

## Pflichttabelle (Abschnitt 4)
| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher -> nachher | Was verlaesst den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|
| N1 · d1476b3b8 | Lobby -> Session -> `start_world`/`open_location`: Identitaet installierter Produktkarten (Manifest, Hash, Laufzeitkontext) | `MultiplayerMapManifest`/`MultiplayerSession`/`MultiplayerWorldRuntime` bleiben Owner; Trennung `verify_identity`/`verify_manifest` | keiner – der Fix betrifft Kartenmanifest/Session | keiner | `review_n1_product_map_identity_verifier` 57/0 |
| N3 · siehe Git-Log | Lobbyaenderung -> `build_manifest_for_map`: Kartenidentitaet je (Pfad, Zeit, Groesse) | `MultiplayerMapManifest` (statischer Cache) bleibt Owner; Lobby ruft nur auf | keiner – der Fix betrifft Kartenmanifest/Session | keiner | `review_n3_manifest_identity_cache_verifier` 17/0 |

## Risiken / offene Punkte
- Aenderungszeit/Groesse als Cache-Schluessel erkennt Inhalt bei gleicher Groesse und Sekunde nicht; deshalb `force_fresh` an allen verbindlichen Stellen.
- Der Identitaetsdeckel (64 MiB) ist ein Plausibilitaetswert, kein Sicherheitsmerkmal: `known` entsteht nur durch lokalen Hashabgleich.
- Manifestuebertragung an Clients erfolgt erst mit dem naechsten Host-Snapshot (z. B. Bereitschaft), nicht beim Setzen; der Test beruecksichtigt das.
- Voller ENet-Test mit zwei 25-MB-Karten braucht ca. 100 s.
