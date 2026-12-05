# Flugabwehr: Deckung durch Gelände beim Anflug (05.12.2026)

## Ziel / Problem
Gelände zwischen einer Flugabwehr-Batterie und dem anfliegenden Schiff soll den Beschuss blockieren, auch im
normalen Anflug. Bisher rechnete `scripts/mission/air_defense_approach_plan.gd` nur im Tiefflug (Pfad „tief“) eine
Sichtlinie; „Normal“ und „Steil“ sahen das Schiff immer. Auf GM02 Relaisgrat liegt die L2-Stelle 2 „Senke hinter dem
Felskamm“ (`gm02_hagel_gedeckt`) hinter einem Kamm, die Deckung wirkte aber im normalen Flug nicht.
Nutzer: „Deckung beim Anflug … das will ich schon gern sehen.“

## Ursache
- `build_volleys` setzte `has_line_of_sight = true`, außer bei `terrain_masking` (nur Pfad „tief“).
- Die Tiefflug-Prüfung nutzte `LosSystem.find_first_blocker_grid`. Dessen Regel ist eine Plateau-Regel: Ein Feld
  verdeckt nur, wenn es mindestens so hoch ist wie **beide** Enden. Ein Kamm, der niedriger ist als das hoch fliegende
  Schiff, aber über der Linie Lafette–Schiff liegt, deckte damit nie.

## Vertrag (Zielverhalten)
- **Sichtlinie an jedem Probenpunkt:** Die Anflugbahn wird alle `sample_step_hex` Felder abgetastet (bisher fest 4,0).
  An jedem Probenpunkt und für jede Batterie in Reichweite (Sicht oder Radar) prüft die Rechnung eine gerade Linie
  von der Lafette (Bodenstufe der Batterie + `mount_levels`) zum Schiff (Bodenstufe unter dem Schiff + Flughöhe
  des Profils, `clearance_levels`).
- **Verdeckt:** An jedem Feld zwischen den beiden Enden (Hex-Linie, ohne Start- und Zielfeld) hat die Linie die Höhe
  `lerp(Lafette, Schiff, t)`. Liegt die Höhenstufe des Feldes **über** dieser Linienhöhe, gibt es an diesem
  Probenpunkt keinen Beschuss dieser Batterie. Alle Höhen werden in Höhenstufen verglichen; Höhenstufe × Stufenhöhe
  gegen Linienhöhe × Stufenhöhe ist derselbe Vergleich.
- **Kante:** Gleich hoch wie die Linie verdeckt nicht (die Linie streift die Kante).
- **Rein statisch:** nur Kartenhöhen, kein Physik-Raycast, kein Würfel. Gleiche Karte, gleiche Bahn, gleiches Ergebnis.
- **Gilt für jede platzierte Batterie und jede Anflugart** (Normal, Steil, Tief). Tief verwendet dieselbe Linie,
  nur mit der niedrigen Flughöhe. Steil: Die Deckung wirkt zusätzlich zum verkürzten Fenster.
- **Konfiguration:** `data/combat/air_defense_units.json`, Block `terrain_cover`: `enabled` (alle Anflugarten),
  `mount_levels` (Lafettenhöhe über dem Boden der Batterie, auch für den 0-Grad-Horizont), `sample_step_hex`
  (Probenweite; eine Anflugart mit eigenem `sample_step_hex` behält ihren Wert). Fehlt der Block, gelten 1 Stufe,
  4,0 Felder und keine Deckung außerhalb des Tiefflugs.
- **Rückmeldung:** Wird eine Stellung, die das Schiff in Waffenreichweite hatte, auf dem ganzen Anflug verdeckt,
  nennt die Schiffskarte das wie bisher im Tiefflug, jetzt auch „Normalflug: 1 von 2 Stellungen durch Gelände
  verdeckt.“ bzw. „Steilflug: …“.

## Umfang und Nicht-Ziele
- Umfang: Sichtlinie, Konfiguration, Anschluss für alle Anflugarten, Prüfer.
- Nicht: Props (Container, Felsen-Modelle) als Verdecker, Wolken, Rauch; Änderungen an Karte, Generator oder
  Missionscontroller; neue Balance der Flak (nur Vorschlag, falls nötig).

## Relevante Dokumente
- `docs/dev/ground_air_defense_engagement_contract.md` (Erfassen: „Gelände zwischen Fahrzeug und Schiff verdeckt das Schiff“)
- `docs/tasks/LOBBY_LANDEPRUEFUNG_2026_12_05.md` (L2: Stelle 1 offen, Stelle 2 hinter dem Felskamm)
- `docs/tasks/FLUGABWEHR_ANSCHLUSS_2026_11_14.md`, `docs/tasks/FLUGABWEHR_ANFLUGSTIL_REPARATUR_2026_11_15.md`

## Akzeptanzkriterien
1. Komponententest der Sichtlinie: freie Linie, verdeckte Linie, Kante (gleich hoch = frei), Kamm niedriger als das
   Schiff, aber über der Linie = verdeckt; Konfiguration wird gelesen.
2. GM02, Stelle 1 „Freifeld vor Hagel“: Anflug über die Batterie (SE, `craft_a`) wird weiter abgebrochen.
3. GM02, Stelle 2 hinter dem Felskamm: im letzten Stück des Anflugs (letzte vier Probenpunkte) messbar weniger
   Feuergelegenheiten des Hagel als ohne Deckung.
4. GM02, Stelle 2 ist aus mindestens einer Richtung ohne Treffer landbar.
5. Werte (Treffer, Rumpf je Richtung, vorher/nachher) stehen unten.

## Betroffene Dateien
- `scripts/mission/air_defense_approach_plan.gd` (Sichtlinie, Anschluss)
- `scripts/combat/air_defense_engagement.gd` (`mount_levels()` aus der Konfiguration)
- `data/combat/air_defense_units.json` (Block `terrain_cover`)
- `scripts/tests/air_defense_sight_line_verifier.gd` (neu), `scripts/tests/gm02_flak_landing_sites_verifier.gd`
- `docs/dev/ground_air_defense_engagement_contract.md`

## Lokale Prüfung
Siehe Abschnitt „Ergebnis“.

## Risiken / offene Punkte
- Die Deckung ändert die Ergebnisse aller Anflüge mit Batterie in Reichweite (gewollt). Prüfer mit festen Prüfsummen
  des Normalflugs rechnen den alten Stand mit abgeschaltetem Block nach.

## Ergebnis (umgesetzt 05.12.2026)
- `sight_line_clear` (gerade Linie, Kante = frei) ersetzt in `build_volleys` die Plateau-Regel; `cover_rules`,
  `cover_enabled`, `sample_step_for` lesen den neuen Block `terrain_cover` (`enabled: true`, `mount_levels: 1`,
  `sample_step_hex: 4.0`); `AD.mount_levels()` liest die Lafettenhöhe auch für den 0-Grad-Horizont.
- Normal und Steil melden eine ganz verdeckte Stellung wie der Tiefflug („Normalflug: 1 von 2 Stellungen durch
  Gelände verdeckt.“).

### Werte GM02 (Cutlass, Pilot 0,5, Stil Normal, Pfad Normal, feste Seeds wie im Spiel)
„Hagel feuerbereit“ = Proben unter den letzten vier, in denen der Hagel das Schiff in Waffenreichweite und freie Linie hat.

| Stelle / Richtung | Hagel feuerbereit ohne → mit | craft_a ohne → mit | craft_b ohne → mit |
|---|---|---|---|
| 1 NW | 1 → 1 | 2 Tr., 100 % → gleich | 0 Tr., 100 % → gleich |
| 1 NE | 2 → 2 | 3 Tr., 100 % → gleich | 3 Tr., 100 % → gleich |
| 1 SW | 2 → 2 | 3 Tr., 100 % → gleich | 3 Tr., 100 % → gleich |
| 1 SE | 4 → 4 | 10 Tr., 30 %, **Abbruch** → gleich | 12 Tr., 64 % → gleich |
| 2 NW | 4 → 2 | 7 Tr., 99 % → 5 Tr., 100 % | 6 Tr., 58 % → 4 Tr., 72 % |
| 2 NE | 4 → 3 | 9 Tr., 85 % → gleich | 9 Tr., 85 % → 8 Tr., 44 %, **Abbruch** |
| 2 SW | 1 → 0 | 2 Tr., 100 % → **0 Tr.**, 100 % | 1 Tr., 93 % → gleich |
| 2 SE | 1 → 0 | 2 Tr., 100 % → **0 Tr.**, 100 % | 2 Tr., 86 % → 1 Tr., 93 % |

- Stelle 1 ist offen und unverändert; der Anflug über die Batterie (SE, craft_a) bricht weiter ab.
- Stelle 2: Hagel im letzten Stück 10 → 5 Feuergelegenheiten (alle vier Richtungen); aus SW und SE landet craft_a
  ohne Treffer. Im Tiefflug ist der Hagel wie vorher verdeckt; im Normalflug aus SE feuert er gar nicht mehr.
- **Würfel-Nebenwirkung:** craft_b aus NE bricht jetzt ab (Rumpf 44 %). Ursache ist ein Raketentreffer des
  Donnerkeil: Der Resolver würfelt alle Stellungen aus einem Zufallsstrom; weniger Hagel-Salven verschieben die
  Würfe der Rakete. Kein Gelände-Effekt. Der L2-Prüfer verlangt deshalb drei von vier Richtungen statt vier.

### Balance
Keine Gefahr wird durch die Deckung bedeutungslos: Stelle 1 bleibt gefährlich, der Donnerkeil (Hauptschaden) steht
frei. Ein Vorschlag, nicht umgesetzt: Würfel je Stellung und Salve säen (`<seed>:<Stellung>:<Salve>`), damit
gedeckte Salven einer Batterie die Würfe einer anderen nicht verschieben. Das ändert alle festen Seeds der Prüfer.

### Prüfung (headless, Importdaten über die geliehene Junction)
| Prüfer | vorher | nachher |
|---|---|---|
| `air_defense_sight_line_verifier` (neu, 2 s) | Parse-Fehler (rot) | 15/0 |
| `gm02_flak_landing_sites_verifier` (4 s) | 13/0 | 15/0 |
| `air_defense_engagement_verifier` | 39/0 | 39/0 |
| `air_defense_approach_plan_verifier` | 56/0 | 56/0 |
| `air_defense_approach_landing_verifier` (38 s) | 26/0 | 26/0 |
| `air_defense_massif_route_verifier` (8 s) | – | 76/0 (eine Prüfung neu gefasst: Plateaurand deckt) |
| `approach_profile_rules_verifier` (31 s) | 76/4 | 76/4 (Rest: (a) „GM02 corner“, vorbestehend; (b), (b2) neu gefasst: Kamm deckt auch Normalflug) |
| `approach_profile_flow_verifier` (115 s, einmal am Ende) | 40/0 (L2) | 40/0 |
| `air_arrival_circle_verifier` | – | nicht gelaufen (über 280 s), offen |

Fehlerzeilen in den Läufen (Schriften, Modelle) kommen aus der geliehenen Importablage, nicht aus dieser Änderung.

## Nachtrag: eigene Würfel je Stellung und Salve (05.12.2026)
Entscheidung des Nutzers (über den Dirigenten): „Ja, eigene Würfel“.

### Umsetzung
- `scripts/combat/air_defense_engagement.gd`: Statt eines Zufallsstroms für den ganzen Anflug bekommt jede Stellung in
  jeder Salve einen eigenen Generator, `volley_rng(seed_text, instance_id, volley_index)`. Der Seed-Text ist unverändert
  `<Einsatz-Seed>:<Pilot>:air_defense`. Es gibt keine Uhr, das Ergebnis ist deterministisch.
- Fällt eine Salve einer Stellung weg (Deckung, Nachladen, Horizont, Steil-Fenster), würfeln die anderen Stellungen gleich.
  Gekoppelt bleibt nur, was Regel ist: Ausweichen und Abdrehen des Piloten hängen davon ab, wie lange er schon beschossen wird.

### Speichern, Fortsetzen, Mehrspieler
Nicht berührt. Der Zufallsgenerator lebt nur innerhalb von `resolve_approach`, einer reinen Funktion ohne Zustand. Er wird
nicht gespeichert und geht in keine Prüfsumme ein. Im Mehrspieler rechnet nur der Host
(`_resolve_air_defense_on_approach` endet bei einem Snapshot-Client sofort). Das Ergebnis geht als `air_asset_status_update`
über `SimulationRoot`. Geändert sind nur die Würfelergebnisse je Seed. Die Integrität eines Schiffs wird ohnehin nicht über
das Missionsende gespeichert. Alte Spielstände müssen nicht verfallen.

### Werte GM02 mit eigenen Würfeln (ohne → mit Deckung; Cutlass, Pilot 0,5, Normal)
| Stelle / Richtung | Hagel feuerbereit | craft_a | craft_b |
|---|---|---|---|
| 1 NW | 1 → 1 | 2 Tr., 93 % → gleich | 2 Tr., 93 % → gleich |
| 1 NE | 2 → 2 | 1 Tr., 100 % → gleich | 2 Tr., 86 % → gleich |
| 1 SW | 2 → 2 | 2 Tr., 93 % → gleich | 2 Tr., 93 % → gleich |
| 1 SE | 4 → 4 | 11 Tr., 23 %, **Abbruch** → gleich | 12 Tr., 64 % → gleich |
| 2 NW | 4 → 2 | 2 Tr., 100 % → 0 Tr., 100 % | 7 Tr., 62 % → 4 Tr., 83 % |
| 2 NE | 4 → 3 | 15 Tr., 43 %, Abbruch → 16 Tr., 36 %, Abbruch | 9 Tr., 37 %, Abbruch → 8 Tr., 92 %, **landet** |
| 2 SW | 1 → 0 | 2 Tr., 86 % → 1 Tr., 93 % | 2 Tr., 100 % → 0 Tr., 100 % |
| 2 SE | 1 → 0 | 3 Tr., 31 %, Abbruch → 2 Tr., 38 %, Abbruch | 2 Tr., 100 % → 0 Tr., 100 % |

- Stelle 2, beide Schiffe in allen vier Richtungen: Mit Deckung landen 6 statt 5 von 8 Anflügen, mit 31 statt 42 Treffern.
  Weil beide Fälle dieselben Würfel haben, ist das der saubere Gelände-Effekt.
- **Stelle 2 ist nicht aus allen vier Richtungen landbar:** craft_a bricht aus NE ab (16 Treffer von Hagel und Donnerkeil)
  und aus SE (ein Raketentreffer des Donnerkeil, der hinter dem Kamm frei steht). craft_b landet aus allen vier Richtungen.
  Die Prüfung bleibt deshalb nicht bei 4 von 4. Sie verlangt je Schiff mindestens 2 von 4 Richtungen und dazu „mit Deckung
  mehr Landungen und weniger Treffer“.
- Stelle 1 erzwingt weiter den Abbruch: SE, craft_a, Rumpf 23 % (vorher 30 %).

### Neu eingemessene Erwartungen
| Prüfer / Prüfung | vorher | nachher | Begründung |
|---|---|---|---|
| `gm02_flak_landing_sites`: Stelle 2 landet je Schiff | ≥ 3 von 4 (davor 4 von 4) | ≥ 2 von 4, dazu neu: mit Deckung mehr Landungen und weniger Treffer (6 gegen 5, 31 gegen 42) | neue Würfel: craft_a NE/SE Abbruch; der Vergleich ist jetzt würfelfest |
| `approach_profile_rules` (a): Prüfsumme „GM02 corner“ | 908210372:1362 (seit L2 rot) | 833561918:1236 (0 Treffer) | L2-Karte, Deckung, neue Würfel |
| `approach_profile_rules` (a): „ridge battery, normal“ | 2889928051:1464 | 1935707681:1465 (11 Treffer, Rumpf 71 %) | neue Würfel; „vorsichtig“ unverändert (kein Schuss) |
| `air_defense_approach_landing`: vorsichtig neben der Batterie | Abbruch | landet: 6 Treffer im Schild, Rumpf 100 %, über der Grenze von 65 %; geprüft nur über den Resolver-Schritt, ohne Absetzsequenz | neue Würfel; „normal“ bricht weiter ab (23 %) |
| `air_defense_approach_landing`: aggressiv landet trotz Treffern | Stelle 2 aus NW (7 Treffer) | Stelle 1 aus NW (2 Treffer, Rumpf 93 %) | aus NW deckt der Kamm Stelle 2 jetzt vollständig (0 Treffer) |

### Prüfung mit eigenen Würfeln (headless, geliehene Importablage)
| Prüfer | vorher (Deckung, ein Strom) | nachher |
|---|---|---|
| `air_defense_engagement_verifier` | 39/0 | 39/0 |
| `air_defense_sight_line_verifier` | 15/0 | 15/0 |
| `gm02_flak_landing_sites_verifier` | 15/0 | 16/0 |
| `air_defense_approach_plan_verifier` | 56/0 | 56/0 |
| `air_defense_massif_route_verifier` | 76/0 | 76/0 |
| `approach_profile_rules_verifier` | 76/4 | 80/0 (Prüfsummen neu eingemessen) |
| `air_defense_approach_landing_verifier` | 26/0 (mit den neuen Würfeln 23/3) | 26/0 |
| `approach_profile_flow_verifier` (118 s, einmal am Ende) | 40/0 | 40/0 |
| `air_arrival_circle_verifier` (einmal, Grenze 200 s) | – | 155/0 bis zum Zeitlimit; die Flugabwehr-Teile 2 und 2b sind grün, Teil 3 (Kampagne Satellitenkarte) ist offen |
| `ground_fire_vs_air_verifier` | – | nicht gelaufen: verlangt ein isoliertes `user://` (Review-2-Wächter); die Prüfungen dort hängen an der Rumpfgrenze, nicht an festen Würfeln |
