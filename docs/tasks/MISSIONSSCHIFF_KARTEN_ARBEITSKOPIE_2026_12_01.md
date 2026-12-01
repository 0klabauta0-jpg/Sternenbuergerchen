# Missionsschiff-Karten: Arbeitskopie auflösen und Anflugwahl über Continue erhalten

**Status 01.12.2026:** geplant. Entstanden aus der Missionscontroller-Aufteilung, Runde 2c (`MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md`). Dort wurde G6 bewusst nicht verlagert.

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
