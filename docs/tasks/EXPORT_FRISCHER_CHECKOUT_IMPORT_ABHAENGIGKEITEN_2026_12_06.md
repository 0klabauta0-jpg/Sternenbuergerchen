# Export aus frischem Checkout: Import-Abhängigkeiten in git (06.12.2026)

Quelle: Fehlersuche exe vom 06.12.2026 (R2/R3), Bau der Heimatbasis-exe aus 1084b3ce6 (407 Texturen nachkopiert), Nachzügler `ui_icons/*.svg.import` (fc8248231) und `satellit_01.glb.import`.

## Ziel / Problem
Ein Export aus einem frischen Checkout von `main` soll ohne fehlende Abhängigkeiten durchlaufen. Bisher fehlten dem Export Texturen und Importdateien, die nur ungetrackt im Hauptcheckout lagen. Folgen in der exe: Modelle laden nicht (`Failed loading resource`), `instantiate()` auf null und in der Release-exe ein Absturz (R3).

## Ursache
- GLBs mit `gltf/embedded_image_handling=1` (Godot-Vorgabe „Texturen herauslösen“) schreiben ihre eingebetteten Bilder beim Import als `<glb>_<bildname>.jpg/png` neben das GLB. Die importierte Szene im Cache verweist auf diese Dateien. Sie lagen nicht in git.
- Ein wirklich frischer `--import` erzeugt die Bilder neu; im Messprojekt passierte das in einem Durchgang. Kaputt wird der Build, sobald ein fremder Import-Cache eingebunden oder kopiert wird: Die Szenen im Cache verweisen dann auf Bilder, die im Build-Ordner fehlen. Genau so entstanden die 408 fehlenden Abhängigkeiten.
- 145 getrackte Assets im Exportumfang hatten keine getrackte `.import`, darunter 44 GLBs (z. B. `satellit_01`, `felsen_20261129`, `polisa_raeume`, `tripo_models_20261124`, `waffen_tripo`, `benit`), Schriften (`ui_fonts`, `smart_mobile_fonts`), `smart_mobile_icons`, Bodentexturen und Hauptmenübilder. Ein frischer Checkout hätte sie mit Vorgabewerten und neuen UIDs importiert, der Hauptcheckout mit seinen lokalen Einstellungen.

## Befund (geprüft gegen fc8248231)
- 408 von 429 getrackten `.glb.import` stehen auf `embedded_image_handling=1`, 21 auf `3`. Die meisten dieser GLBs (Kenney usw.) haben keine eingebetteten Bilder.
- Tatsächlich herausgelöst werden **407 Texturen aus 54 GLBs** im Exportumfang, zusammen 64,4 MB: `art/tripo_models_20261124` 247, `Assets/curated/polisa_raeume_20261201` 70, `felsen_20261129` 27, `paket01_requisiten_20261128` 24, `art/waffen_tripo_20261128` 18, `art/benit_20261202` 12, `frachtcontainer_20261128` 3, `versorgung_kit_20261124` 3, `satellit_20261129` 1, `wrack_20261129` 1, `art/figuren_test_20261128` 1.
- Alle 406 im Hauptcheckout vorhandenen Textur-Importe stehen auf `compress/mode=0` (verlustfrei, mit Mipmaps). So sieht das Spiel heute aus.

## Entscheidung: Variante A (Texturen samt `.import` ins Repo)

| | A: herausgelöste Texturen in git | B: eingebettet (`embedded_image_handling=3`) |
|---|---|---|
| Repo-Größe | +64,4 MB Bilder (+ ~0,4 MB `.import`); Pack heute 8,4 GB, also < 1 % | +0 |
| Importzeit (Messprojekt, 6 GLBs, 198 Texturen) | 20,5 s | 5,7 s |
| Import-Cache (dasselbe) | 32,6 MB | 59,3 MB |
| Bild | unverändert: `CompressedTexture2D`, 198/198 mit Mipmaps | `ImageTexture` **ohne Mipmaps** (0/198): Flimmern/Aliasing in der Iso-Ansicht aus der Entfernung |
| Aufwand | Dateien aufnehmen | 54 GLB-Importe umstellen, Vorher/Nachher-Bilder |

Variante B ändert sichtbar das Bild, Variante A nicht. Die Mehrkosten von A sind im Verhältnis zur Repogröße klein. Variante 2 (Basis Universal) ist verlustbehaftet und transkodiert beim Laden, sie scheidet ebenfalls aus.

Lizenz: Alle aufgenommenen Bilder stammen aus eigenen Tripo-Modellen (Tripo-Ordner, `benit`, `felsen`, `polisa_raeume`, `paket01`, `frachtcontainer`, `versorgung_kit`, `satellit`, `wrack`), keine Sonniss-Dateien.

## Umfang
- 407 herausgelöste Texturen samt `.import` aufgenommen. 406 davon sind byte-gleich aus dem Hauptcheckout übernommen, damit bleiben die UIDs gleich, die der Hauptcheckout schon im Cache hat. Die eine Textur von `soldat_test_01` stammt aus der frischen Extraktion. Abgleich: siehe Prüfung.
- 145 fehlende `.import` aufgenommen, ebenfalls aus dem Hauptcheckout (Quellen byte-gleich, Einstellungen wie lokal benutzt).
- Neuer Prüfer `scripts/tests/tracked_import_dependencies_verifier.py` (Python, nur `git ls-files`, ohne Godot):
  - A: jede importierte Asset-Datei im Exportumfang hat eine getrackte `.import`.
  - B: zu jeder getrackten `.import` ist die Quelle getrackt.
  - C: jeder `res://`-Verweis in einer `.import` ist getrackt.
  - D: herausgelöste GLB-Texturen (Namen aus dem GLB-JSON vorhergesagt) samt `.import` sind getrackt.
  - E: jede `ext_resource` in `.tscn`/`.tres` zeigt auf eine getrackte Datei.
  - Exportumfang heißt: ohne `.gdignore`-Ordner und ohne die `exclude_filter_patterns` aus `data/export_runtime_package_contract.json` (z. B. `docs/**`).

## Nicht-Ziele
- Keine Umstellung der Texturkompression (`compress/mode=0` → VRAM komprimiert). Das wäre eine eigene Leistungsentscheidung mit Bildvergleich.
- Bilder unter `docs/` (vom Export ausgeschlossen) bekommen keine `.import`.
- Keine Änderung an `export_presets.cfg` (R1 `.f32` regelt das Release-Skript über `include_filter_patterns`).
- Kein Null-sicherer Lade-Helfer (R3b), eigener Auftrag.

## Zustandsbesitz
Keine Laufzeitlogik geändert. Es kommen nur Assets, Importdateien und ein Prüfer dazu.

## Akzeptanzkriterien
- [x] `tracked_import_dependencies_verifier.py` grün.
- [x] Baukopie aus `git archive` dieses Zweigs mit eigenem Cache, ohne Junction: Import, Export, pckdeps mit 0 fehlenden Abhängigkeiten und 0 „Failed loading resource“.

## Betroffene Dateien
- 957 Asset-/Importdateien (siehe Commit), `scripts/tests/tracked_import_dependencies_verifier.py`, diese Task-Datei, `docs/IMPLEMENTATION_STATUS.md` (angehängt).

## Lokale Prüfung
- `python scripts/tests/tracked_import_dependencies_verifier.py` → 6/0 auf diesem Zweig. Auf main fc8248231 rot: A 145, D 28 Fälle.
- Vorhersage der Texturnamen (Prüfung D) gegen die echte Extraktion: Die frische Importkopie von main hat genau 407 Texturen herausgelöst. Der Prüfer sagt genau diese 407 vorher (`soldat_test_01`: Godot kürzt die Endung im Bildnamen, `get_basename()`).
- Abgleich der übernommenen Dateien mit der frischen Extraktion: 406/406 Bilder byte-gleich, alle 957 neuen `.import` mit gleichem `[params]`-Block. Die eine im Hauptcheckout fehlende Textur (`soldat_test_01`) stammt aus der Extraktion.
- Messprojekt A gegen B: siehe Tabelle oben (6 GLBs, je ein frischer `--import`, Probe lädt alle Materialtexturen).
- **Baulauf** aus `git archive a3fc02e98`, eigener leerer Cache, keine Junction, Filter wie `export_runtime_release.ps1` (`exclude_filter_patterns`/`include_filter_patterns`):
  - `--import` rc=0, 514 s. Danach liegen außerhalb von `docs/` (146 Doku-Bilder, vom Export ausgeschlossen) und `*.uid` (per `.gitignore` ungetrackt) **keine** neuen Dateien im Baum. Der Checkout ist also vollständig.
  - `--export-release "Windows Desktop"` rc=0, 188 s, `.pck` 1,07 GB, 28 266 Einträge, `heightmap_plateaus_3.f32` enthalten.
  - `pckdeps.py`: **0 fehlende Abhängigkeiten** (0 Blöcke übersprungen).
  - Import- und Exportlog: **0** „Failed loading resource“, 0 `ERROR`, 0 `SCRIPT ERROR`. Es gibt 21 Warnungen, nur „invalid UID … using text path“ (fehlende `.uid`) und ein übergroßes Doku-Bild.
- Nach dem Rebase auf main 6f0156a61 (Zweigspitze 28f6fe0d5): `git archive` in dieselbe Baukopie entpackt, inkrementeller Import mit ihrem eigenen Cache, dann Export und pckdeps. Ergebnis: Import rc=0, Export rc=0, 0 fehlend, 0 „Failed loading resource“, 0 `ERROR`. Prüfer 6/0. Beim Rebase ging `orbit_map.svg.import` an die main-Fassung (andere UID).
- Zum Vergleich main fc8248231 mit frischem Cache: Export rc=0, pckdeps 0 fehlend. Godot löst die Texturen beim ersten `--import` selbst heraus (536 s). Der Fehler entstand nur mit eingebundenem oder kopiertem Cache. Mit diesem Zweig hängt der Build nicht mehr davon ab, ob der Cache frisch ist.

## Risiken / offene Punkte
- **Hauptcheckout beim Fast-forward:** Die neuen Dateien liegen dort schon ungetrackt. `git merge --ff-only` bricht deshalb mit „untracked working tree files would be overwritten“ ab. Inhalt ist byte-gleich. Vorgehen für den Dirigenten steht in der Übergabenotiz.
- Andere Worktrees, die ungetrackte Kopien dieser Dateien haben, stoßen beim Aktualisieren auf dieselbe Meldung.
- Neue Tripo-GLBs: Nach dem ersten Import müssen die herausgelösten Bilder samt `.import` mit committet werden. Der Prüfer meldet sie sonst unter D.
- Offen, nicht Teil dieses Auftrags: `*.uid` ist per `.gitignore` ungetrackt. Szenen fallen deshalb auf den Textpfad zurück und Godot warnt. Das funktioniert, ist aber Rauschen im Log.
- Offen: Die herausgelösten Texturen laufen verlustfrei, also unkomprimiert im VRAM (heutiger Stand). Eine Umstellung auf VRAM-Kompression wäre ein eigener Leistungsauftrag mit Bildvergleich.
