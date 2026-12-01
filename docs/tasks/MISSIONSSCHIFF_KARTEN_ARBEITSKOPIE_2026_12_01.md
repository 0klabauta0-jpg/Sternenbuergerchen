# Missionsschiff-Karten: Arbeitskopie auflösen und Anflugwahl über Continue erhalten

**Status 01.12.2026:** Schritt A umgesetzt (Branch `task/anflugwahl-continue-20261201`), Schritt B offen. Entstanden aus der Missionscontroller-Aufteilung, Runde 2c (`MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md`). Dort wurde G6 bewusst nicht verlagert.

## Ziel / Problem

1. **Spielfehler (bestätigt auf `607769922`, Probe `scripts/tests/mca_r2c_approach_continue_probe.gd`):** Eine im Einsatz gewählte Anflugeinstellung geht beim Datei-Continue verloren.
   - Betroffen sind Stil, Anflugart und Ankunft, zum Beispiel aggressiv / tief / circle. Nach Continue stehen Karte, Einzelfelder und `MetaLayerFlow._mission_planning_state` wieder auf normal / normal / land.
   - Vor dem Speichern trägt der exportierte Transportstand die gewählten Werte noch.
   - Der nächste Absetzstart liest `_current_arrival_mode`, der Spieler fliegt also mit dem Standard.
2. **Struktur:** Die Karte des ausgewählten Schiffs liegt zusätzlich als **bidirektionale Arbeitskopie** in 14 Einzelfeldern `_mission_drop_*`, dazu kommen LZ, Anforderung und die vier `_current_approach_*`/`_current_arrival_mode`.
   - In 21 von 45 schreibenden Funktionen wird ein Feld geändert und erst später über `_store_selected_mission_dropship_plan` in die Karte zurückgeschrieben. Bis dahin ist die Karte veraltet.
   - `get_planning_state` hat eine Nebenwirkung, denn es schreibt in die Kartenliste zurück.
   - `commit_station_crew_handoff` schreibt beide Seiten. Der Checkpoint setzt beide Seiten getrennt.
   - Belege: `MISSIONSCONTROLLER_AUFTEILUNG_BESITZBELEGE_R2C_2026_12_01.md`.

## Ursache des Spielfehlers

- `transport_checkpoint.FIELDS` enthält die Anflugfelder nicht. Nach `publish` stehen die Einzelfelder auf ihren Deklarationswerten (Controller ~522–525).
- `campaign_active_world_transaction.gd:94` übernimmt danach `controller.get_planning_state()`. Dabei schreibt `_write_current_mission_dropship_state_to_card` (Controller ~12838–12840) die Standardwerte aus den Einzelfeldern in die Karte zurück.
- Ob die Karte unmittelbar nach `publish` noch stimmt, ist nicht getrennt gemessen. Das Ergebnis ist in beiden Fällen dasselbe.

## Umfang

- **Schritt A (Fix):** Nach dem Veröffentlichen eines Transport-Checkpoints die Einzelfelder der Arbeitskopie aus der Karte des ausgewählten Schiffs laden. Dafür gibt es bereits den Kartenlade-Pfad `_apply_mission_dropship_card_selection` bzw. seine Teilmenge für die Anflugfelder. Das muss passieren, bevor ein Zurückschreiben laufen kann.
  - Das Speicherformat bleibt unverändert. Die Karte ist die gespeicherte Quelle, Altstände ohne die Werte ergeben den Standard.
  - Regressionstest: Die Probe wird zum Verifier mit dem Erwartungswert „Wahl bleibt erhalten“, ergänzt um einen Absetzstart nach Continue (Kreisen).
- **Schritt B (Struktur):** Die Karte wird zur einzigen Quelle des Kartenstands.
  - Die Auswahl (`_mission_drop_craft_id`) wird getrennt als Präsentation/Eingabe geführt.
  - Die Einzelfelder werden zur reinen Lese-Projektion oder entfallen. Schreiber ändern die Karte über Commands eines Karten-Owners (`scripts/mission/`).
  - `get_planning_state` wird nebenwirkungsfrei.
  - Danach kann G6 wie G4/G5 verlagert werden. Material dafür liegt im Scratchpad der Aufteilungssitzung (verworfener 1:1-Owner und Patchplan) und ist ausdrücklich nur Inventar, kein Zielbild.

## Nicht-Ziele

- Keine Änderung am Drahtformat des Dropship-Snapshots.
- Kein Umbau der LZ-Platzierung (Eingabezustand).

## Auffälligkeit Winkel

Der Winkel-Handler setzt `_current_approach_index`, übernimmt den Winkel aber bei gelandetem Schiff nicht in die Karte: Die Karte bleibt NW, das Feld zeigt SE. Das ist in Schritt B zu klären.

## Akzeptanz

- Die Anflugwahl (Stil, Art, Ankunft, Winkel) übersteht Menü-Speichern und Datei-Continue. Der nächste Absetzstart nutzt sie.
- Ein Altstand ohne die Werte lädt mit dem Standard.
- `get_planning_state` ändert den danach exportierten Transportstand nicht (`mca_r2c_dropship_cards_verifier` meldet heute `export_changes_after_get_planning_state=true`).
- Nachweise wie in der Aufteilung, vorher/nachher: `mca_r2c_dropship_cards_verifier` 42/0, Datei-Continue, ENet-Quittung.

## Betroffene Dateien

`scripts/tests/mission_tactical_sandbox_controller.gd`, `scripts/mission/transport_checkpoint.gd` (nur falls nötig), `scripts/mission/campaign_active_world_transaction.gd` (nur lesend prüfen), neue Owner-Datei in Schritt B.

## Risiken

- Schritt B berührt rund 116 Controllerfunktionen. Er braucht dieselbe Vorher/Nachher-Disziplin wie die Aufteilung.
- Kartenwechsel und Host-Snapshot laufen heute über dieselbe Arbeitskopie.

## Durchführung Schritt A (01.12.2026)

**Tatsächliche Ursache (enger als oben vermutet).** Die gespeicherte Karte behält die Wahl über Speichern, Codec, `prepare` und `publish` hinweg. Gemessen wurde das mit Zwischenausgaben an jeder Station: Export `circle`, Rundlauf `circle`, `prepare` `circle`.
- Jeder **Lesezugriff** auf die Karten, also `_get_mission_dropship_card_entries` und damit `_find_mission_dropship_card_entry` und `get_planning_state`, legt die Arbeitskopie über eine Kopie der ausgewählten Karte.
- Direkt nach `publish` steht die Arbeitskopie noch auf den Deklarationswerten. Jeder Leser sieht deshalb normal/normal/land.
- Das nächste Zurückschreiben, zuerst `get_planning_state` in der Continue-Transaktion, trägt diesen Stand in die gespeicherte Karte ein.

**Fix.**
- `_publish_transport_checkpoint` ruft nach `TRANSPORT_CHECKPOINT.publish` die Funktion `_load_approach_choice_from_selected_card()` auf.
- Diese lädt Winkel, Stil, Anflugart und Ankunft aus der **gespeicherten** Karte in `_mission_drop_cards`, nicht über den Lesepfad.
- Fehlt ein Wert, gilt der Standard.
- Speicherformat, `transport_checkpoint.gd` und Drahtformat bleiben unverändert.

**Nachweise (vorher = Controller ohne Fix, sonst gleicher Stand):**
- `anflugwahl_continue_20261201_verifier`: echter Menü-Speichern- und Datei-Continue-Pfad, Kreisen angeboten.
  - Vorher: 8 FAIL, danach Abbruch am fehlenden Ladeaufruf.
  - Nachher: 55/0.
  - Geprüft werden Karte, Arbeitskopie und Flow-Planungsstand nach Continue, Auswahl und `get_planning_state` danach, die effektive Ankunft und der Absetzstart (`circle`) sowie ein Altstand ohne Werte (Standard).
- `mca_r2c_dropship_cards_verifier`: vorher 41/2, nachher 43/0.
  - Die Ladeprüfung wurde berichtigt. Die Fixture speichert die Karte mit aggressiv/tief/circle, die Arbeitskopie bleibt auf dem Standard.
  - Der alte Vergleich „dieselben Karten wie die Quelle“ war nur grün, weil das Laden die gespeicherte Wahl verwarf.
  - Jetzt gilt: alles wie die Quelle, nur Stil/Art/Ankunft aus der gespeicherten Karte.
- Unverändert grün: `controller_api_surface` 2272/0, `transport_checkpoint` 66/0, `pilot_choice_continue_20261130` 66/0, `flight_command_ack_enet` 39/0, `mca_g1` 39/0, `air_arrival_circle` 166/0.
- Unverändert vorbestehend rot (auf blankem `main` gleich): `campaign_active_mission_continue` 87/2, Hochladen in der Heimatbasis.

**Bleibt offen (Schritt B).**
- Der Winkel: Bei gelandetem Schiff übernimmt der Winkel-Handler den Winkel weder in die Karte noch in das Feld. Nach dem Laden zeigt die Karte den Winkel aus der Absetzfolge.
- Die Probe `mca_r2c_approach_continue_probe` meldet deshalb weiter `BESTAETIGT_KARTE_NACH_CONTINUE_VERLOREN`. Sie verlangt Winkel SE, und der Winkel wurde schon vor dem Speichern nicht übernommen.
- Die Lese-Überlagerung selbst ist die Arbeitskopie, die Schritt B auflöst.
