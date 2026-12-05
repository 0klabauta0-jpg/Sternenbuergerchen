# Bodengestuetzte Flugabwehr gegen anfliegende Schiffe (Contract)

Stand 15.11.2026. Nutzerentscheidungen vom 14.11. sind mit **[N]** markiert. Alles andere ist Vorschlag
des Grafik-Strangs und noch nicht vom Nutzer bestaetigt.

## Zweck
Die Fahrzeuge "Hagel" (Flak-Lkw) und "Donnerkeil" (Raketen-Lkw) sollen im Spiel etwas tun: Sie erfassen ein
Schiff im Landeanflug, schiessen darauf, und der Pilot entscheidet mit seinem Koennen, wie viel das Schiff
abbekommt. Zuerst als Gegner **[N]**.

## Was es schon gibt und hier weiterverwendet wird
- Warnung vor Schaden, Statusmodell des Luftfahrzeugs: `docs/dev/air_asset_threat_damage_contract.md`,
  `scripts/combat/air_asset_threat_resolver.gd` (rechnet ein Risiko ohne Wuerfel, hat keinen Aufrufer im Spiel).
- Schild und Rumpf eines Schiffs: `scripts/tactical/space_component_systems.gd` (`apply_hit`: erst Schild, dann
  Rumpf), Bauteile aus `data/space/ship_components.json`.
- Pilotenkoennen: `dropship_piloting` der Figur (0..1), wie bei der Landegenauigkeit.
- Gesaeter Zufall: gleiche Bauart wie `scripts/mission/dropship_lz_accuracy_contract.gd`.
- Panzerbrechende Infanteriewaffen: `rocket_launcher` und `rail_gun` in `scripts/core/weapon_data.gd`.

## Stand der Umsetzung
| Teil | Stand |
| --- | --- |
| Werte der beiden Fahrzeuge | `data/combat/air_defense_units.json` |
| Regelkern Anflug gegen Flugabwehr, gewuerfelt | `scripts/combat/air_defense_engagement.gd`, geprueft durch `scripts/tests/air_defense_engagement_verifier.gd` |
| Anschluss an den echten Landeanflug: Fahrzeuge aus den Map-Props, Salven entlang des Anflugwegs, Schaden am Schiff, Abbruch oder Landung | `scripts/mission/air_defense_approach_plan.gd`, ein Aufruf in `_try_start_drop_sequence`; geprueft durch `air_defense_approach_plan_verifier` und `air_defense_approach_landing_verifier`. Task `docs/tasks/FLUGABWEHR_ANSCHLUSS_2026_11_14.md` |
| Schaden am Schiff im Spiel | `AirAssetStatus`-Integritaet je Schiff (0..100 = Rumpfanteil) ueber `air_asset_status_update` in `SimulationRoot` |
| Reparatur der Integritaet | Servicepad-Reparatur (`_repair_ground_ship_at_service`) setzt auch den `AirAssetStatus` auf 100 / intakt; gleicher Preis, gleiche Bedingungen. Task `docs/tasks/FLUGABWEHR_ANFLUGSTIL_REPARATUR_2026_11_15.md` |
| Integritaet ueber das Missionsende | **nicht gespeichert**; Befund mit Belegen in der Task-Datei vom 15.11. |
| Anflugstil je Schiff (statt Abfrage "abdrehen?") | `approach_style` in Schiffskarte und Planungszustand, Befehl `set_dropship_approach_style`, Dreier-Zeile "Vorsichtig / Normal / Aggressiv" in der Schiffskarte; Regeln unten |
| Tiefflug mit Preis | Profil `low` bei "vorsichtig", Streukreis der Kampagnen-Feldlandung x 1,5 |
| Anflugart je Schiff (Steil / Normal / Tief) | umgesetzt am 22.11. (Abschnitt LA): zweite Zeile "Anflug:" in der Schiffskarte, Planungszustand `approach_path`, Befehl `set_dropship_approach_path`; Regeln im Abschnitt "Anflugart" unten |
| Sichtlinie gegen Gelaende im Anflug | umgesetzt fuer **jede Anflugart** (05.12., Task `docs/tasks/FLUGABWEHR_DECKUNG_ANFLUG_2026_12_05.md`): gerade Linie Lafette -> Schiff ueber die Hoehenstufen, Block `terrain_cover`; vorher nur "Tief" (22.11.) |
| Unfall im Anflug (Steil / Tief), auch ohne Flugabwehr am Ort | umgesetzt am 22.11.: Rumpf -20 bis -40 Punkte, Landung geht weiter |
| Absturz im Anflug | **offen**; Zerstoerung wird zum erzwungenen Abbruch mit Rumpf 1 % |
| Start und Abholen (Abflug) unter Beschuss | **offen** |
| Fahrzeug als Einheit am Boden (Besatzung, Schaden, Herausschiessen, Uebernehmen) | **offen**, Regeln unten |
| Panzerfaust und Schienengewehr im Laden | **offen**, Preisvorschlag unten |
| Transportschiff fuer Fahrzeuge | **offen**, eigenes Modell und eigene Regel |

Der Regelkern besitzt keinen Zustand. Er liefert einen Vorschlag (`runtime_authority = "SimulationRoot"`,
`ui_sets_gameplay_truth = false`); wer ihn aufruft, schreibt das Ergebnis fest.

## Regeln im Anflug (umgesetzt im Regelkern)

### Erfassen
- Ein Fahrzeug sieht ein Schiff per Radar (grosse Reichweite) oder mit den Augen der Besatzung (kurze Reichweite).
- **0-Grad-Horizont [N]:** Radar und Waffe wirken nur auf Ziele auf oder ueber der eigenen Hoehe. Liegt das
  Schiff tiefer als die Lafette, wird es weder erfasst noch beschossen. Die Lafette sitzt eine Hoehenstufe
  ueber dem Boden des Fahrzeugs.
- Gelaende zwischen Fahrzeug und Schiff verdeckt das Schiff (Sichtlinie), bei jeder Anflugart (05.12.):
  An jedem Probenpunkt (`terrain_cover.sample_step_hex`, 4 Felder) eine gerade Linie von der Lafette (Boden +
  `terrain_cover.mount_levels`) zum Schiff (Boden unter dem Schiff + Flughoehe). Ein Feld dazwischen, dessen Hoehenstufe
  ueber der Linienhoehe an dieser Stelle liegt, verdeckt; gleich hoch (Kante) verdeckt nicht. Rein statisch aus den
  Kartenhoehen, `sight_line_clear` in `air_defense_approach_plan.gd`. `terrain_cover.enabled = false` schaltet die
  Deckung ausser im Tiefflug ab.
- **Tiefflug [N]:** Anflugprofil `low` haelt eine Hoehenstufe ueber dem Boden unter dem Schiff, `normal` sechs.
  Tiefflug ueber tieferem Gelaende bleibt damit unter dem Horizont einer Stellung auf dem Kamm. Auf gleicher
  Hoehe wie die Stellung schuetzt er nicht. Preis: Landegenauigkeit schlechter (Streukreis x 1,5,
  `approach_profiles.low.lz_radius_factor`), umgesetzt am 15.11.

### Anflugstil je Schiff (umgesetzt am 15.11.)
Vorschlag des Grafik-Strangs, vom Nutzer am 14.11. als Richtung bestaetigt: Abdrehen, Tiefflug, Weiterfliegen.
| Stil | Profil | unter Beschuss | Preis |
| --- | --- | --- | --- |
| Vorsichtig | `low` | abdrehen | Streukreis der Landung x 1,5 |
| Normal (Standard) | `normal` | abdrehen | - |
| Aggressiv | `normal` | weiter anfliegen, Landung trotz Treffern, Meldung "Flugabwehr: N Treffer, Rumpf N %" | Schaden |
- Unbekannter Stil gilt als "normal"; der Befehl `set_dropship_approach_style` lehnt ihn ab.
- Auch bei "aggressiv" dreht der Pilot unter 35 % Rumpf von sich aus ab; Zerstoerung bleibt erzwungener Abbruch
  mit Rumpf 1 %.
- Der Stil wird je Schiff gespeichert wie der Anflugwinkel (Schiffskarte, Planungszustand, Netzbefehl).
- Der "Donnerkeil" braucht Radar. Der "Hagel" kann auch nach Sicht richten.

### Anflugart je Schiff (Abschnitt LA, 22.11.2026)
Zweite Achse neben dem Stil, fuer jeden Anflug mit Landung (Kampagne und Skirmish, Landefaehre und Jaeger).
Alle Zahlen stehen in `data/combat/air_defense_units.json`, Block `approach_paths`; fehlt der Block, verhaelt
sich jede Art wie "Normal". Regelkern: `scripts/mission/air_defense_approach_plan.gd` (`resolve` mit
`approach_path`), geprueft durch `approach_profile_rules_verifier` und `approach_profile_flow_verifier`.
| Art | Flugabwehr | Unfallrisiko |
| --- | --- | --- |
| Normal (Standard) | rechnet exakt wie vor LA, kein Wurf | keines |
| Steil | kuerzere Zeit im Wirkbereich, **je Stellung** gerechnet: von den Salven, in denen das Schiff in der Waffenreichweite (Minimum bis Maximum) dieser Stellung liegt, bleiben die letzten `ceil(n x 0,6)` (`exposure_factor`); in den frueheren hat diese Stellung keine Spur auf das Schiff und muss es neu erfassen (Warnung, Aufschaltung). Bei n = 1 oder 2 faellt nichts weg, ab n = 3 mindestens eine Salve; Gelaendedeckung wie bei jeder Anflugart (seit 05.12.), Flughoehe wie der Stil | `pmax` 0,15 |
| Tief | Flughoehe `low`; fuer jede Stellung und jeden Stuetzpunkt (alle 4 Felder plus LZ, `sample_step_hex`) wird die Sichtlinie gegen die Hoehenstufen der Karte geprueft, zwischen Lafette (Boden + 1) und Schiff (seit 05.12. dieselbe gerade Linie wie bei jeder Anflugart; vorher die Plateau-Regel von `LosSystem.find_first_blocker_grid`). Eine Stellung, die nie freie Sicht hat, greift nicht ein | `pmax` 0,25 |
- Unfallwahrscheinlichkeit = `pmax x (1 - Pilot)^2`. "Pilot" ist die Flugfertigkeit des Piloten fuer dieses
  Schiff: `dropship_piloting` bei der Landefaehre, `fighter_piloting` beim Jaeger (gilt fuer die ganze
  Anflugrechnung, auch Flugabwehr und Landegenauigkeit). Landefaehre oder Jaeger sagt der `craft_type` der
  Schiffskarte ("fighter" = Jaeger, alles andere Landefaehre), nicht der Modellname. Hat ein Jaeger-Pilot kein
  `fighter_piloting` (Kampagnen-Piloten fuehren nur `dropship_piloting`; im Skirmish setzt die Startkonfiguration
  beide auf 0,75), gilt sein `dropship_piloting` wie vor LA, sonst 0,5.
- Ein Wurf je Anflug, gesaet mit demselben Text wie die Salven (`<Schiff><LZ>:air_defense`), plus
  `:approach_path:<Art>`; derselbe Befehl liefert dasselbe Ergebnis. Folge eines Unfalls: Rumpf minus 20 bis 40
  Prozentpunkte (`accident.hull_loss_min_percent` / `_max_percent`), nie unter 1 %; die Landung geht weiter.
  Wird der Anflug von der Flugabwehr abgebrochen, wird nicht gegen den Unfall gewuerfelt.
- Der Unfallwurf laeuft auch, wenn am Ort keine Flugabwehr steht (Fruehausstieg in `_resolve_air_defense_on_approach`
  gilt nur noch fuer "Normal").
- Ergebnis des Anflugs: `path_report` mit `stations_total`, `stations_in_range` (Stellungen, die das Schiff in
  Waffenreichweite hatten), `stations_masked` (Instanz-IDs, davon nie freie Sicht), `window` (`in_range`, `kept`,
  `factor`, je Stellung `stations`) und `accident` (`probability`, `roll`, `occurred`, `hull_loss`, `reason`).
  Rueckmeldung der Schiffskarte: "Tiefflug: 1 von 2 Stellungen durch Gelaende verdeckt." (seit 05.12. auch
  "Normalflug: ..." und "Steilflug: ...") (gezaehlt werden nur
  Stellungen, die das Schiff in Waffenreichweite hatten) und/oder "Unfall im Tiefflug: Rumpf -30 %." (nach dem
  Flugabwehr-Satz, falls es einen gibt). Nach Flak-Treffern steht die Rumpfzahl einmal, nach dem Unfall:
  "Flugabwehr: 2 Treffer. Unfall im Steilflug: Rumpf -30 %, jetzt 55 %."
- Wirkung auf GM02 (Zaehlung der Feuergelegenheiten ohne Wuerfel, alle Landezellen im Umkreis 30 der Stellungen x
  vier Anflugwinkel, `approach_profile_rules_verifier` (c3)): Steil 0,6 nimmt dem Hagel rund 47 %, dem Donnerkeil
  rund 20 % (zwei Raketen, Nachladen 3); bei 0,5 sind es rund 63 % und 31 %. Tief verdeckt auf GM02 eine
  Stellung ganz in etwa 4 % der Anfluege; wenigstens einige Salven verdeckt sind es in etwa 57 %.
- Die Hoehenstufen der Karte gelten als Verdecker, auch wo ein Feld nicht `blocks_los` traegt (Huegel haben das
  in den Karten nicht gesetzt).

### Warnung vor Schaden
- Der erste Kontakt ist nur eine Meldung ("Radar erfasst"). Der "Donnerkeil" braucht danach einen Schritt zum
  Aufschalten ("aufgeschaltet"), erst dann startet eine Rakete.
- Nach der ersten Salve, die auf das Schiff geht, steht die Entscheidung: **weiter anfliegen oder abdrehen [N]**.

### Wuerfeln
Der Anflug laeuft in Salven. Jede Salve wird gewuerfelt, gesaet ueber Schiff, Landezone und Pilot.
Seit 05.12. hat jede Stellung in jeder Salve eigene Wuerfel (`volley_rng`: Seed-Text + Stellungs-ID + Salvenindex,
keine Uhr). Feuert eine Stellung nicht (Deckung, Nachladen, Horizont), verschiebt das die Wuerfe der anderen nicht.
- **Hagel:** 8 Schuss je Salve, jeder Schuss einzeln. Trefferchance 0,30, ab halber Reichweite fallend bis auf
  die Haelfte, mal (1 - Ausweichen). 7 Schaden je Treffer.
- **Donnerkeil:** eine Rakete, dann drei Salven Nachladen, zwei Raketen an Bord. Trefferchance 0,70, durch
  Ausweichen gemindert. 55 Schaden.
- **Flares [N]:** Hat das Schiff Flares und reagiert der Pilot (Wurf, 0,35 + 0,60 x Koennen), verbraucht er
  eins; es lenkt die Rakete mit 0,75 ab. Cutlass und Buccaneer tragen vorlaeufig je 2.
- Schaden geht erst in den Schild, dann in den Rumpf. Ohne Beschuss laedt der Schild nach.

### Der Pilot [N]
| Koennen | reagiert nach | Ausweichen danach | braucht zum Abdrehen noch |
| --- | --- | --- | --- |
| 0,0 | 3 Salven unter Beschuss | 0,15 | 2 Salven |
| 0,5 | 2 Salven | 0,38 | 1 Salve |
| 1,0 | sofort | 0,60 | keine |

- Vor der Reaktion weicht das Schiff nicht aus.
- Abdrehen beginnt erst, wenn der Pilot reagiert hat, fruehestens nach der ersten Salve.
- Faellt der Rumpf unter 35 %, dreht der Pilot von sich aus ab, auch gegen den Befehl.

### Was dabei herauskommt (je 400 Wuerfe, ein Fahrzeug, Anflug bis auf 4 Felder)
| Schiff | Gegner | Pilot 0,1 weiter | Pilot 0,1 dreht ab | Pilot 0,9 dreht ab |
| --- | --- | --- | --- | --- |
| Cutlass (Schild 48, Rumpf 100) | Hagel | Rumpf im Mittel 46 %, 9 Verluste | 72 %, kein Verlust | 100 % |
| Cutlass | Donnerkeil | 81 % | 81 % | 99 % |
| Buccaneer (Schild 24) | Hagel | 25 %, 62 Verluste | 48 %, 3 Verluste | 100 % |
| Buccaneer | Donnerkeil | 65 % | 65 % | 96 % |

Ein einzelner Treffer zerstoert kein Schiff **[N]**.

## Die Fahrzeuge
| | Hagel | Donnerkeil |
| --- | --- | --- |
| Besatzung | Fahrer (Kabine), Schuetze (offener Stand) | Fahrer, Bediener (beide Kabine) |
| Rumpf | 220 | 180 |
| Schild / Kraftwerk **[N]** | Groesse 1, Guete D (`shield_s1`, `power_s1`) | ebenso |
| Sicht der Besatzung | 14 Felder | 14 Felder |
| Radar | 30 Felder | 60 Felder |
| Waffenreichweite | bis 16 Felder | 6 bis 45 Felder |
| Bodenziele | ja | nein |
| Preis (Gefechtspunkte) | 260 | 320 |

Zum Vergleich: Cutlass 340, Buccaneer 230, Veteran 145 Punkte. Aufruestbar spaeter **[N]**.

## Regeln am Boden (Vorschlag, nicht umgesetzt)
- **Schaden:** Nur panzerbrechende Waffen (`rocket_launcher`, `rail_gun`) schaedigen Schild und Rumpf. Gewehre
  treffen nur ungeschuetzte Besatzung.
- **Herausschiessen [N: ja]:** Der Schuetze des "Hagel" sitzt offen und ist mit Deckung 40 normal treffbar.
  Besatzung in der Kabine trifft nur eine panzerbrechende Waffe (Kabinentreffer statt Rumpftreffer, mit Abzug).
- **Ohne Besatzung:** ohne Schuetze oder Bediener kein Feuer, ohne Fahrer keine Bewegung.
- **Uebernehmen [N: ja]:** Steht ein Fahrzeug ohne lebende Besatzung da, steigt eine eigene Figur vom Nachbarfeld
  als Zeitaktion ein (8 s). Das Fahrzeug wechselt die Seite. Fahren braucht `ground_vehicle_handling`; den
  Schuetzenplatz kann jeder besetzen, ohne Ausbildung mit Abzug.
- **Ziel "Flugabwehr ausschalten":** erfuellt, wenn kein Fahrzeug der Gruppe mehr feuern kann (zerstoert,
  besatzungslos oder uebernommen). Heute zaehlt nur, ob alle Gegner der Gruppe tot sind.
- **Konter im Laden:** Panzerfaust (`rocket_launcher`) 60 Punkte, Schienengewehr (`rail_gun`) 75 Punkte. Beide
  Waffen gibt es, sie stehen nur nicht im Laden.

## Nicht-Ziele
- Keine Flugsimulation. Der Anflug bleibt eine Folge von Salven.
- Kein Fahrzeug in Spielerhand, bevor es ein Transportschiff und Fahrregeln gibt.

## Offene Entscheidungen
- Was ein abgebrochener Anflug kostet (Treibstoff, Zeit). Eine Abfrage "abdrehen?" waehrend des Anflugs gibt es
  nicht; der vorher gewaehlte Anflugstil entscheidet.
- Ob die Integritaet ueber das Missionsende gespeichert wird.
- Flares je Schiffstyp und ob sie Geld kosten.
- Ob ein uebernommenes Fahrzeug gegen feindliche Schiffe eingesetzt werden kann.

## Pruefung
`godot --headless -s scripts/tests/air_defense_engagement_verifier.gd` (37 Pruefpunkte).
`godot --headless --path . -s scripts/tests/air_defense_sight_line_verifier.gd` (Sichtlinie: frei, verdeckt, Kante, Konfiguration).
`godot --headless --path . -s scripts/tests/air_defense_approach_plan_verifier.gd` (32 Pruefpunkte, GM02-Kartendaten).
`godot --headless --path . -s scripts/tests/air_defense_approach_landing_verifier.gd` (25 Pruefpunkte, echter Controller auf GM02).
`godot --headless --path . -s scripts/tests/map_services_verifier_20261114.gd` (Reparatur am Servicepad, auch `AirAssetStatus`).
