# Missionscontroller-Aufteilung R2c · Besitzbelege G6 Missionsschiff-Karten (01.12.2026)

**Basis:** `607769922` (Controller mit 41.017 Zeilen). Nur gelesen, kein Godot-Lauf. Owner, Test und Patchplan liegen unter `…R2C…`.

## 1. Felder

| Gruppe | Felder | Schreibstellen / Nutzungen |
|---|---|---|
| Kartenliste | `_mission_drop_cards` | 9 / 23 |
| Auswahl | `_mission_drop_craft_id` | 5 / 70 |
| Spiegel des ausgewählten Schiffs | `_mission_drop_source`, `_display_name`, `_title_text`, `_texture_path`, `_state`, `_pilot_text`, `_status_line`, `_progress`, `_eta_seconds`, `_pilot_unit_id`, `_pilot_display_name`, `_pilot_portrait_path`, `_passenger_count`, `_return_requested` | 97 zusammen |
| LZ / Anforderung des ausgewählten Schiffs | `_lz_position`, `_has_lz_position`, `_drop_ship_requested`, `_drop_ship_staged` | 40 |
| Anflugwahl | `_current_approach_index`, `_current_approach_style`, `_current_approach_path`, `_current_arrival_mode` | 17 |
| Schiffsübergreifend | `_drop_ship_cooldown_remaining` (Tick), `_live_drop_bootstrap_consumed` | 9 |
| Eingabe | `_is_lz_placement_armed`, `_lz_placement_craft_id` | 9 |

**Gehören `_current_approach_style/_path`, `_current_arrival_mode` zur Kartenwahrheit oder sind sie Eingabevorgabe (G7)?** Die Belege zeigen eindeutig: Sie gehören zur Karte. `_apply_mission_dropship_card_selection` (13037ff.) lädt sie aus der Karte; ab der zweiten Karte gilt der Standardwert, wenn der Schlüssel fehlt. `_write_current_mission_dropship_state_to_card` schreibt sie mit `approach_style`, `approach_path` und `arrival_mode` in die Karte zurück. Die Selektoren `_select_approach_*` speichern sie danach. Das gilt genauso für `_current_approach_index` (`approach_angle`). Die vier Felder gehören also zur Arbeitskopie der Karte und nicht zu G7.

## 2. Kernfrage: Ist die Spiegelung abgeleitet oder eine eigene Quelle?

**Befund: Sie ist eine bidirektionale Arbeitskopie (Write-back-Cache) und keine abgeleitete Projektion.**

- **Karte → Felder.** `_apply_mission_dropship_card_selection` setzt die 14 Spiegelfelder, die LZ-Felder, die Anforderungsfelder und die Anflugfelder aus der Karte. Aufgerufen wird es bei:
  - Auswahlwechsel (`_select_mission_dropship_craft` 13013)
  - Host-Snapshot auf dem Client (`apply_authoritative_mission_dropship_snapshot`, nach Merge der Kartenliste)
  - Meta-Planung (`set_planning_state`)

  In diesen Fällen **gewinnt die Karte**.
- **Felder → Karte.** `_store_selected_mission_dropship_plan` (12659) baut die Liste über `_build_mission_drop_cards_snapshot` → `_write_current_mission_dropship_state_to_card` neu auf. Für das ausgewählte Schiff **gewinnen die Felder**; eine Ausnahme ist `state`/`progress` bei aktiver Sequenz, die aus G5 kommen. Diesen Weg nutzen auch `get_planning_state` (1684), die periodische Projektion (16991) und `28073`.
- **Schreiber, die nur die Felder ändern und sich auf den späteren Rückschreibvorgang verlassen.** 24 der 45 Schreibfunktionen schreiben im selben Aufruf zurück. Ohne eigenes Zurückschreiben arbeiten:
  - `_advance_primary_drop_sequence_unloading` (passenger_count, progress)
  - `_begin_drop_sequence_outbound_for_sequence` (state, passenger_count, return_requested, progress)
  - `_complete_parallel_drop_sequence_return`
  - `_resolve_air_defense_on_approach` (requested)
  - `retire_location_craft_visit`, `retire_polisa_service_ship`, `retire_polisa_service_after_home` (state, craft_id, `has_lz_position`)
  - `commit_station_crew_handoff` (Pilotfelder; schreibt **doppelt**, nämlich Karte über `_update_mission_dropship_card_fields` und Felder; der Rückschreibvorgang kommt danach über `finalize_station_craft_update`)

  In diesen Fällen bleibt die Karte bis zum nächsten Zurückschreiben veraltet.
- **Bei Widerspruch gilt:**
  - Für das ausgewählte Schiff gewinnen beim nächsten Zurückschreiben die Felder. `_update_mission_dropship_card_fields(ausgewählt, …)` wird überschrieben, deshalb aktualisieren die Aufrufer für das ausgewählte Schiff beide Seiten bzw. nur nicht ausgewählte Schiffe (z. B. OUTBOUND-Ende 38420ff.).
  - Für nicht ausgewählte Schiffe ist die Karte allein die Quelle.
  - Beim Auswahlwechsel, beim Host-Snapshot und bei der Planung gewinnt die Karte.
  - Der Checkpoint-Publish setzt **beide** Seiten getrennt über `set` (`transport_checkpoint.FIELDS` enthält Kartenliste und alle Spiegelfelder).
- **Nebenwirkung beim Lesen.** `get_planning_state` (1587ff.) schreibt `_mission_drop_progress` und ruft `_store_selected_mission_dropship_plan` auf. Wer den Planungsstand liest, verändert dabei die Kartenliste. Das bleibt unverändert.
- **Möglicher Befund, nicht verifiziert.** Der Checkpoint-Publish setzt die Anflugfelder nicht; sie stehen nicht in `FIELDS`. Werden sie nach einem Continue nicht über eine Auswahl aus der Karte neu geladen, kann das nächste Zurückschreiben die Anflugwahl der Karte mit dem Standardwert überschreiben. Das ist als eigener Prüfpunkt für den Verhaltens-Agenten gedacht (Continue mit gewähltem Anflugstil, danach Absetzen).

**Folge für das Zielbild.** Die Belege tragen eine „nur abgeleitete Projektion“ nicht. Rund 100 Schreibstellen in 45 Funktionen ändern die Felder als Quelle. Deshalb habe ich **1:1 verlagert, ohne die Doppelhaltung zu verschärfen**: Die Kartenliste und die Arbeitskopie liegen im selben Owner und haben ihre bisherige Semantik. Das Auflösen (Arbeitskopie → Projektion, ein Command je Kartenänderung) ist ein eigener Folgetask; Voraussetzung ist eine Prüfung jedes Schreibers ohne Zurückschreiben.

**Auswahl.** `_mission_drop_craft_id` bleibt vorerst **im Owner**. Sie ist der Schlüssel, unter dem die Arbeitskopie zurückgeschrieben wird, und sie ist ein Checkpointfeld. Würde man sie in die Präsentation trennen, lägen die Invarianten des Rückschreibens in zwei Objekten. Die Trennung gehört in denselben Folgetask.

**LZ-Platzierung.** `_is_lz_placement_armed` und `_lz_placement_craft_id` sind reiner Eingabezustand und bleiben am Controller. Die Belege zeigen nur Ein- und Ausschalten und die Zielwahl in der Platzierungsbedienung.

## 3. Ownerwahl

**Eigener Owner `scripts/mission/mission_dropship_cards_state.gd`.** Die Lebenszeit entspricht `MissionTransportState` (Controller- bzw. Ortsinstanz, ein gemeinsamer Checkpointblock), der Änderungsgrund ist aber ein anderer:

- `MissionTransportState` hält die Präsenzplanung je Einheit.
- G6 hält die Host-Kartenliste je Schiff mit Snapshot-Merge und Sanitierung, außerdem die Arbeitskopie des ausgewählten Schiffs. Geschrieben wird G6 von UI-Selektoren, Netzbefehlen und dem Sequenzfortschritt.

Eine Erweiterung von `MissionTransportState` würde die Doppelhaltung in den Präsenz-Owner tragen. G5 (`MissionDropSequenceState`) hat eine andere Lebenszeit, nämlich eine Sequenz.

**Commands:** `replace_cards(cards)` (9×), `set_lz(pos)` / `clear_lz()` (nur für echte Paare, je 2×), `advance_cooldown(delta)` (Tick, 2×), `start_cooldown(s)` (2×), `reset()`; Leseabfrage `is_cooling_down()`. Die Arbeitskopie besteht aus öffentlichen, typisierten Feldern, die der Controller direkt beschreibt (Zählung im Patchplan). Die Kartenlogik mit Sanitierer, Projektionen und Rückschreiben bleibt im Controller und arbeitet auf `_cards.<feld>`.

## 4. Hotpaths

- **Pro Bild bzw. Tick:** In `_process` (1018) und im Ordertick (2636) läuft der Abbau der Abklingzeit, jetzt als `advance_cooldown`. Außerdem lesen bereits vorhandene Funktionen je Tick die Karte: `_store_active_drop_sequence_card`, die per INBOUND/OUTBOUND die Kartenliste sanitiert, sowie `_refresh_world_overlays` und die Kartensignaturen im periodischen HUD.
- **Nach dem Patch laufen alle rund 550 Zugriffe im Controller (einschließlich Command-Aufrufen) über `_cards.<feld>`.** Das sind typisierte, statisch aufgelöste Memberzugriffe. Es gibt **0 Property-Getter** im Controller; die Properties dienen nur noch externen Zugriffen. Es entstehen keine neuen `duplicate`- oder `str`-Aufrufe. Bestehende Kosten (Kartensanitierung je Zurückschreiben, `duplicate(true)` in `_write_current…`, Kartensignaturen) sind unverändert.

## 5. Externe Zugriffe

- **Produktiv:**
  - `transport_checkpoint` (FIELDS mit 15 Spiegelfeldern plus Kartenliste, LZ, Anforderung, Abklingzeit, Bootstrap; `get`/`set`/`owner_stamp`)
  - `meta_layer_flow` 4541 (`get("_mission_drop_cards")`)
  - `campaign_active_scene_preflight` 71 (`set("_live_drop_bootstrap_consumed", true)`)
  - `mission_a5_dropship_presenter` 92 und 181 (`get("_mission_drop_craft_id")`)
- **Tests:** 26 Dateien. `polisa_actual_station_collision_verifier` 78 ruft `.clear()` auf der geholten Kartenliste auf, deshalb braucht es einen Referenz-Getter.
- **Folge:** Für alle 26 Namen gibt es eine Property mit Referenz-Getter und einem Setter ohne Kopie.

## 6. Risiken

- Das Patchvolumen ist groß: 116 ganze Funktionen. Ein paralleler Eingriff in eine dieser Funktionen macht den jeweiligen Eintrag ungültig; die Eindeutigkeitsprüfung erkennt das.
- `var _cards: MISSION_DROPSHIP_CARDS_STATE` (Preload-Konstante als Typ) muss kompilieren, so wie in R2b.
- Die Doppelhaltung bleibt bestehen. Das ist dokumentiert und nicht verschärft.
