# Ausrüstung: Figurenvorschau zeigt Ersatzpille (06.12.2026)

## Ziel / Problem
Playtest der exe (Stand `0c4a4030f`): Im Bildschirm „Leute und Material" zeigt die Figurenvorschau in der Spalte
„Ausrüstung" (Anja Voss, Truppführer, Anzug) statt der Figur eine orange Kapsel mit pinkem Block.

## Ursache
- Die vier Tripo-Soldaten (`art/figuren_soldat_20261128/soldat_*_01.glb`) werden mit
  `gltf/embedded_image_handling=1` (Texturen auslagern) importiert. Der Import schreibt dabei je Figur drei Bilder
  neben das GLB (`*_basecolor.jpg`, `*_normal.jpg`, `*_metallic-*_roughness.png`); die importierte Szene verweist auf
  diese Dateien.
- Diese zwölf Bilder samt `.import` waren nie versioniert (im Hauptcheckout nur ungetrackt vorhanden). Eine Kopie
  ohne sie (Exportquelle, Worktree mit geliehener Importablage) kann die GLB-Szene nicht laden
  („Can't load dependency … basecolor.jpg"). Die exe des Nutzers enthält die Bilder nicht.
- Folge in `terrain_map_3d_view._create_unit_proxy`: kein Modell → strenger Pfad setzt den pinken Block
  `MissingAsset_unit_model_*` (`_add_runtime_missing_asset_marker`), und weil der Basis-Akteur nicht `team_alpha`
  ist, kommt die Lesbarkeits-Kapsel `UnitBodyReadabilityCore` in Teamfarbe (orange) dazu.
- Der Fehler tritt überall auf, wo die Bilder fehlen, nicht nur im Export; mit den lokalen ungetrackten Bildern im
  Hauptcheckout sieht der Editor dagegen die Figur.

## Umfang
1. Die zwölf ausgelagerten Figurentexturen samt `.import` und die vier fehlenden `*_team_maske.png.import`
   versionieren (unverändert aus dem Hauptcheckout, gleiche UIDs).
2. Härtung: Die Figurenvorschau entfernt Fehlerkennzeichen der Einsatzkarte (pinker Block, Lesbarkeits-Kapsel) und
   zeigt bei fehlendem Modell eine ruhige, nicht pinke Ersatzfläche.

## Nicht-Ziele
- Keine Umstellung der Importeinstellung (Einbetten statt Auslagern) – das wäre ein schreibender Reimport.
- Andere ungetrackte ausgelagerte Texturen (`Assets/Trip/…`, `Assets/paket01`, `Assets/curated`, `art/figuren_test_…`)
  nur auflisten, nicht in diesem Task versionieren.
- Einsatzkarte: Fehlermarken dort bleiben unverändert (sie sind dort gewollt sichtbar).

## Relevante Dokumente
`docs/dev/model_scale_contract.md` (keine stille Ersatzfigur im Einsatz), `STILGUIDE.md`,
`docs/dev/graphics_reference_revision_contract.md`.

## Akzeptanzkriterien
- Für jede Startfigur einer neuen Kampagne (mindestens Anja Voss, Tomas Ibarra) lädt die Vorschau ein Tripo-Modell
  (`unit_model_family == tripo_soldier`), ohne `MissingAsset_*`, `UnitBodyReadabilityCore` oder `ModelErrorMarker`.
- Ohne ladbares Modell zeigt die Vorschau kein pinkes Material.
- Vorher-Nachher-Bild der Ausrüstungsansicht in gleicher Ansicht.

## Betroffene Dateien
- `art/figuren_soldat_20261128/*` (neu versioniert)
- `scripts/ui/components/personnel_body_preview.gd`
- `scripts/tests/personnel_preview_start_figures_verifier.gd` (neu)

## Lokale Prüfung
`godot_console --headless --path . -s res://scripts/tests/personnel_preview_start_figures_verifier.gd`
(APPDATA umbiegen), Nachbarn `personnel_body_preview_feet_verifier`.

## Beleg ohne langen Exportlauf
Der Inhalt eines pck lässt sich ohne Export prüfen: Pfadnamen stehen im Klartext im pck, z. B.
`grep -a -c "soldat_suit_01_soldat_suit_01_basecolor.jpg" Sternenbuergerchen.pck`. Im pck vom 06.12. fehlen sie.
Ein frischer Git-Checkout ohne die Bilder reproduziert den Fehler headless ebenso.

## Risiken / offen
- Andere Modelle mit ausgelagerten, ungetrackten Texturen können in der exe ebenso ausfallen (Liste in der NOTIZ).
- Ob die Exportquelle Git-Stand oder Hauptcheckout war, ist nicht belegt; mit versionierten Bildern ist beides gut.

## Zusatz: Auswahlecken am Hinweisziel blinken nicht (06.12.2026)
Playtest: Die vier orangen Ecken um das Fach „Primär“ (Hinweis „Hier per Drag and Drop ausrüsten“) blinken beim Öffnen,
bis man darauf klickt („Das nervt voll“).

Befund: Die Ecken selbst werden statisch gezeichnet. Der Hinweispfeil zeichnete sich aber auch im Eckmodus jedes Bild neu
(`_process` → `queue_redraw`, gedacht für das Pulsieren des Pfeils). Im frischen Kampagnenstand, auch mit erzwungenem
Neuaufbau des Panels, bei 1280 und 1920, blieb der Zustand headless und gerendert ruhig (Amber-Pixel konstant). Das
konkrete Blinken aus dem Playtest ist damit **nicht nachgestellt**.

Akzeptanz:
- Ecken am Hinweisziel markieren ruhig und dauerhaft: einmal Einblenden in 0,3 s (`UiTokens.T_300`), danach Deckkraft 1,
  keine Alpha- oder Skalierungsanimation, kein Tween, kein Neuzeichnen je Bild. Mit „Bewegungen reduzieren“ sofort voll.
- Der Hinweis (Text, Karte) bleibt.
- Zentral: `campaign_hint_arrow.gd` (Eckmodus aller Hinweise) und `UiSelectionCorners.appear_once()` (Leisteneintrag als
  Hinweisziel, `homebase_operations_presenter.set_hint_highlight`). Der Pfeilmodus pulsiert unverändert.
- Neu eingeblendet wird nur bei neuem Hinweistext oder nach dem Ausblenden, nicht bei jedem Neuaufbau des Ziels.

Prüfung: `hint_corners_calm_verifier` (neu), Nachbarn `campaign_hint_arrow_component_verifier`,
`campaign_hint_arrows_toggle_verifier`.
