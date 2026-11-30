# RF-B1 · Nebenauftragsbelohnung aus dem Buchungsergebnis melden (30.11.2026)

Sammel-Task: `docs/tasks/REVIEWFIXES_2026_11_30.md`, Auftrag: `docs/tasks/REVIEWFIXES_AUFTRAG_2026_11_30.md` (Paket B1). Branch `task/rf-b1-nebenauftrag-20261130`, Basis `5cf155cba`.

## Ziel / Problem
Die Abschlussmeldung eines Nebenauftrags ("Nebenauftrag erledigt: ...") muss genau das nennen, was gebucht wurde und was ausstehend ist.
`SingleplayerRuntimeAdapter._side_job_message` baute die Gegenstandsliste aus `receipt.reward` (der versprochenen Menge) und hängte danach
"Lager voll – X liegt bereit" für `side_items_pending` an. Bei Teilbuchung stand die falsche Stückzahl in der Meldung, und derselbe Gegenstand
erschien zugleich als erhalten und als ausstehend. Der Verifier `side_jobs_nachtrag_verifier.gd` prüfte nur den zweiten, korrekten Formatter
`SingleplayerSupplyState.side_job_message`, den das Spiel nie aufrief.

## Ursache
Zwei Formatter für dieselbe Meldung. Der produktive (Adapter) las die Belohnungsdefinition, der getestete (Versorgung) las das Buchungsergebnis.
Zusätzlich wählte `_admit_side_recruit` den Anzeigenamen der Person aus einer kurzen Liste per `name_seed % 8`, während der Versorgungsformatter
`side_recruit_name` (16 Namen, Hash der Kennung) benutzt; eine namentliche Ankündigung hätte eine andere Person genannt als die aufgenommene.

## Umfang
- Adapter `_side_job_message` ruft nur noch `SUPPLY.side_job_message(receipt, reward_result, labels, factions)`; Fraktionsnamen aus dem Kampagnenstand.
- Fachliche Quelle der Mengen: `reward_result.side_items_booked` / `side_items_pending` aus `_reward`/`_book_side_items`. Credits, Ruf, Rekruten (Namen) kommen weiter aus dem Beleg.
- Reihenfolge der Meldung: Credits, gebucht, "Lager voll – …", Personen, Ruf.
- `_admit_side_recruit` bekommt den Namen aus `SUPPLY.side_recruit_name(job_id, number, index)`, so stimmt die Ankündigung mit dem Kaderprofil überein.
- Neuer Verifier `scripts/tests/side_job_report_b1_verifier.gd` über den echten Missionsabschluss.

## Nicht-Ziele
Keine Änderung an Buchungsregeln, Lagerkapazität, Belegen, Wiederholung/Abklingzeit, Speicherformat. Keine UI-Änderung (die Auswertung zeigt `side_job_message` unverändert).
Alte Spielstände sind nicht Gegenstand (neue Version = alte Saves verfallen).

## Relevante Contracts / Dokumente
`docs/dev/side_jobs_n1_design.md`, `docs/ARCHITECTURE.md` (Versorgung bucht, Adapter meldet nur), `docs/tasks/REVIEWFIXES_AUFTRAG_2026_11_30.md` Abschnitt 4 und B1.

## Pflichtnachweis Zustandsbesitz
| Fix / Commit | Spielpfad und fachlicher Zustand | Owner vorher → nachher | Was verlässt den Missionscontroller? | Verbleibender Zugriff | Nachweis |
|---|---|---|---|---|---|
| Nebenauftragsmeldung | Einsatzende → `record_mission_result` → `apply_reward` → Meldung; Buchungsergebnis des Versorgungsstands | Versorgungsstand (`SingleplayerSupplyState`) bucht und formatiert; Adapter reicht durch (vorher: Adapter formatierte aus der Belohnungsdefinition) | keiner – der Fix betrifft die Abschlussmeldung im Runtime-Adapter | keiner neu | `side_job_report_b1_verifier.gd` |

## Akzeptanzkriterien
1. Leeres Lager: Lager +Versprochenes, ausstehend leer, Meldung nennt die volle Menge ohne "Lager voll".
2. Teilweise gefülltes Lager: Lager +gebuchte Teilmenge, ausstehend = Rest, Meldung nennt gebuchte Teilmenge und den Rest als "Lager voll – …" (kein Gegenstand doppelt als erhalten).
3. Volles Lager: nichts im Lager, alles ausstehend, Meldung nur "Lager voll – …".
4. Credits, Ruf, Rekruten unverändert; der genannte Rekrutenname ist der Anzeigename der aufgenommenen Person.
5. Wiederholte Abschlussquittung (`apply_reward` mit gleicher completion_id, zweites Einsatzende): keine erneute Buchung, keine zweite Meldung.

## Betroffene Dateien
`scripts/meta/singleplayer_runtime_adapter.gd` (`_side_job_message`, Aufruf, `_admit_side_recruit` nur Namensquelle), `scripts/tests/side_job_report_b1_verifier.gd`, diese Datei.
`scripts/tests/side_jobs_rewards_verifier.gd` (eine Quellprüfung: der Adapter ruft jetzt `SUPPLY.side_job_message(...)`, der Text steht dort).
`scripts/core/singleplayer_supply_state.gd` blieb unverändert: der vorhandene Formatter erfüllt die Kriterien.

## Lokale Prüfung
Mit dem seriellen Lauf (`run_godot.sh`, isoliertes Profil). Die Meta-Szene braucht die `.import`-Deskriptoren der untrackten Assets im Worktree (wurden aus dem Hauptcheckout kopiert, nicht committet).
- `side_job_report_b1_verifier.gd`, `side_jobs_nachtrag_verifier.gd`, `side_jobs_rewards_verifier.gd`, `side_jobs_rules_verifier.gd`, `side_jobs_campaign_flow_verifier.gd`.

## Ergebnis (30.11.2026, Godot 4.6.2 headless, isoliertes Profil)
Vorher (Commit `bcd48efd1`, Test ohne Fix): `SIDE_JOB_REPORT_B1 passed=37 failed=3`. Die drei Fehler: Teilbuchung meldet "2× Rakete" plus "Rakete liegt bereit" (Lager +1, ausstehend 1); volles Lager meldet Raketenwerfer und 2× Rakete als erhalten und zugleich als "liegt bereit"; Freiwilliger wird als "1 neue Person" gemeldet.
Nachher (Commit `7a5aaf412`): `SIDE_JOB_REPORT_B1 passed=40 failed=0`.
Bestehende Verifier nachher: `SIDE_JOBS_NACHTRAG passed=46 failed=0`, `SIDE_JOBS_RULES passed=119 failed=0`, `SIDE_JOBS_CAMPAIGN_FLOW passed=71 failed=0`, `SIDE_JOBS_REWARDS passed=99 failed=0` (vorher 98/1, nur wegen der Quellprüfung auf den alten Meldungstext, angepasst).
Hinweis zum Testaufbau: Im Worktree fehlten die untrackten `.import`-Deskriptoren der Assets; sie wurden aus dem Hauptcheckout kopiert (nicht committet). Die Kampagnenvorläufer des Laborauftrags laufen über Adapterbefehle (wie `campaign_craft_loss_fixture`), nicht über Flug.

## Risiken / offene Punkte
- Zwei Rekruten pro Auftrag sind im Datenmodell erlaubt (0..2); der Formatter nennt alle Namen, die Aufnahme folgt erst bei der Heimlandung ("trifft bei der Heimlandung ein").
- Der Test setzt das Lager per Füllgut direkt im Versorgungsbehälter (reiner Testaufbau).
