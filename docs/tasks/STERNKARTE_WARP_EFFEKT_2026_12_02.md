# Sternkarte: Warp-Effekt am Schiff

## Ziel und Ursache
Die bisherige kreisfoermige Ladeblase soll durch eine ansprechendere Raumschiff-/Warp-Animation ersetzt werden. Die sichtbare Flug- und Ladeinformation bleibt erhalten. Der Nutzer wuenscht ausserdem, dass das grosse Planetenhex den alten kleinen Orbitmarker ersetzt; diese unabhaengige Bedienkorrektur wird separat bearbeitet.

## Umfang und Besitz
Nur die Darstellung auf der Sternkartenleinwand aendern: eine schmale, in Flugrichtung ausgerichtete Energiehuelle mit bewegtem Schweif um die bestehende Schiffssilhouette. Der bestehende Reisebesitzer liefert Richtung, Phase und Fortschritt; UI erzeugt keine neue Flugwahrheit. Der bestehende Ladehinweis bleibt lesbar; bei reduzierter Bewegung steht der Effekt still. Kein neues Gameplay, keine Anpassung der Reise- oder Treibstoffregeln.

## Vorlage und Akzeptanz
Eigene 2D-Zielvorlage `docs/art/warp_20261202/warp_ziel.png`, erzeugt mit OpenAI-Bildgenerierung am 02.12.2026: kleiner elfenbein-/petrolfarbener Dropship in laenglicher cyanfarbener Energiewelle mit feinen Schweiflinien auf dunkler Sternkarte; SHA-256 `ed00dff1bbe24a162a4f0296ef8d500ccc2ccb29712005ea1d8de66028f2faf4`. Dies ist ein Konzept, keine native Aufnahme. Der Effekt wird als leichtgewichtige native 2D-Animation umgesetzt; die vorhandene Schiffsgrafik bleibt die tatsaechliche Schiffsdarstellung.

Fortschritt, Flugrichtung, mehrere Schiffe und Ladeanzeige pruefen; reduzierter Modus ohne zeitabhaengige Bewegung. Vergleich in echter Godot-Sternkarte bei gleicher Kamera, mit Bewegung und reduziert. Bestehende Orbit-/Kartentests sowie gezielten Geometriepruefer ausfuehren. Bilder und Ursachen fuer Abweichungen zur Vorlage dokumentieren.

## Dateien und Risiken
`scripts/ui/star_map_canvas.gd`, gezielter Verifier, diese Taskdatei und Vorlage. Die Zeichengeometrie darf Schiffsmarken, Kartenlabels oder Mausklicks nicht blockieren. Performance bei mehreren Schiffen begrenzen; keinerlei neue Assets oder SceneTree-Rebuilds pro Frame. Visuelle Abnahme nur anhand nativer Aufnahmen und Bewegung beurteilen.

## Vorlage und erster nativer Kandidat
Bildgenerator-Prompt: "Create one clean concept reference for a 2D top-down science-fiction strategy game starmap warp effect, NOT a spaceship design. Show a tiny clear warm-ivory and deep-petrol arrow-shaped dropship at center, traveling upward-right inside a streamlined elongated asymmetric cyan/teal energy wake, thin luminous curved layered streaks trailing backward, subtle warm amber highlights, little pinprick particles, elegant restrained energy lens not a circular bubble. Dark navy starmap background with faint hex grid. Painterly frontier science fiction art direction, clean legible silhouette at small size, nonphotorealistic polished game UI, no lettering, no logo. One image, landscape." Keine Eingabebilder. Die Vorlage ist ein Gestaltungsziel und kein importiertes Modell.

Die Huelle wird nativ als wenige flache, schiffsausrichtige Polygone und Stroemungslinien gezeichnet; die Schiffssilhouette stammt weiterhin aus der vorhandenen Anwendung. Fortschritt steht als Prozenttext und Linie in derselben Kapsel. Die Geometrieprobe besteht 6/0, darunter Richtung, Bewegung und zeitunabhaengige reduzierte Bewegung. Native Forward+/D3D12-Aufnahmen, 1280×720, Fortschritt 50 %, zeigen Gesamtansicht und 3x-Kamera, normal und reduziert. Sie zeigen eine deutlich einfachere, transparente Linieninterpretation der weich gemalten Zielvorlage; visueller und zeitlicher Feinschliff bleibt gegenueber der Vorlage erkennbar. Ein vollstaendiger interaktiver Spieltest und GPU-Leistungsmessung sind nicht behauptet.

- `warp_native_0.png` SHA-256 `61dc16dcd928c310bf6c0f6ece18426e36d6f0bd70449ad18eac8a1060216aae`
- `warp_native_1.png` SHA-256 `44239e9230531797a1d3010745824788589595ef5b6e21a35a17bcbb06b635f2`
- `warp_native_zoom_0.png` SHA-256 `753d3c020791a47df6236765765185ecc36cebc7f1c14f40307c90d64810fb82`
- `warp_native_zoom_1.png` SHA-256 `0ae9955e1b9f0335ca320e46a2e67d24c3e2b609a919d7cbb7668a25f4a17e27`

Integrierter Nachlauf vor dem Orbitmarker-Umbau: `star_map_o9_verifier` 218/0, Prozesscode 0, keine Engine-/Skriptfehler oder ObjectDB-/Ressourcenwarnungen im Lauf. Die sechs Geometrie-/Animationspruefungen bestanden ebenfalls. Diese Befunde pruefen den Effekt und die bestehende Bedienung; der vom Nutzer gewuenschte neue Orbitmarker und das Boерner-Hintergrundbild sind gesondert in Arbeit.

## Revision 05.12.2026: Texturierter Warp mit Bewegung nach der Vorlage
Nutzerbefund: Der Warp "sah anders aus als der, den du mir gezeigt hast"; er soll schicker wirken als ein statisches Gebilde. Tripo ist freigegeben.

**Ursache.** Die erste Fassung zeichnete nur zwei flache Polygone, einen Umriss und vier kurze Striche. Die weich gemalte Huelle, die langen Schweiflinien, die Goldstreifen und das Triebwerksgluehen der Vorlage fehlten; die Bewegung beschraenkte sich auf vier wandernde Striche.

**Umsetzung (nur Darstellung, Besitz unveraendert).** `get_warp_bubbles()` liefert zusaetzlich `length`, `stage`, `reveal`, `flow`, `pulse`, `intensity` aus der reinen Funktion `warp_visual_state(phase, progress, reduced)`. Phase, Fortschritt und Richtung kommen weiter aus dem Reisebesitzer (`_travel`); es entsteht keine neue Flugwahrheit.
- Aufladen (`quantum`, Fortschritt < 18 %): Die Huelle waechst vom Schiff nach hinten, der Schnitt blendet weich ein, das Gluehen pulsiert (2,4 Hz), der Fluss beschleunigt.
- Sprung (ab 18 %): volle Laenge, schneller UV-Fluss der Cyan- und Goldbaender nach hinten, Funken treiben vom Triebwerk weg.
- Ankunft (Wechsel `quantum` -> `orbit`): 0,5 s heller Blitz (Cyan-Hof, Sandsaum #E5B77D, knochenweisser Kern #DBCAAA wie der Vollbild-Warpblitz in `scripts/ui/transition_warp.gd`) mit Druckwellenring ueber dem Weltbild, unter Marken und Schildern.
- Ortskarte laden (`approach`): ruhiger Zwischenzustand mit halber Laenge.
- Reduzierte Bewegung (`UiMotion`): volle, stehende Huelle; Fluss, Puls und Blitz entfallen; das Bild haengt nicht von der Zeit ab.

**Warum kein eigener Shader-Knoten.** Huelle, Schiffsmarken, Kartenschilder und Warptext werden alle im `_draw` derselben Leinwand gezeichnet. Ein Material gilt immer fuer das ganze CanvasItem; ein Kind-Knoten mit Shader liegt entweder ueber allen Marken und Schildern oder (hinter dem Eltern-Knoten) unter dem opaken Kartenhintergrund. Deshalb bleibt der Effekt in der bestehenden Zeichenreihenfolge (nach dem Weltbild, vor Marken/Schildern) und bewegt sich ueber UV-Verschiebung auf einer `CanvasTexture` mit Wiederholung sowie Modulation. Pro Frame werden keine Nodes gebaut; je Schiff sind es rund 20 Zeichenbefehle mit festen Punktzahlen (Huelle 2x2 Vierecke, zwei Baender je 30 Punkte, Glut, 9 Funken). Mischung ist die normale Canvas-Mischung mit gerader Alpha, nicht additiv.

**Grafik.** `art/starmap_warp_20261205/`: `warp_huelle.png` (aus der Vorlage: gedreht, Schiff entfernt, Hintergrund abgezogen), kachelbare `warp_schweif_cyan.png`/`warp_schweif_gold.png` und `warp_glut.png`, erzeugt mit `tools/build_starmap_warp_textures.py`; Anker in `warp_anker.json`. Tripo: eine Bildtrennung (`tripo_split_image`, Task `01a2476c-7ef8-7622-b17a-45fa7ec344c6`, 0 Credits laut Kreditregeln) auf der gedrehten Vorlage. Sie lieferte nur eine Ebene mit fast vollstaendigem Hintergrund und war als Ebenenquelle unbrauchbar; Tripo bietet ueber MCP keine Bild-aus-Text-Erzeugung. Eingabe, Ausgabe und Pruefsummen: `docs/art/warp_20261205/bildquellen.json`. Die `.import`-Dateien wurden in einer eigenen Pruefkopie mit eigenem Import-Cache erzeugt (Parameter wie die uebrigen Texturen: verlustfrei, ohne Mipmaps); `Image.load_from_file` bleibt nur als Rueckfall ohne Import.

**Belege (nativ, Forward+/D3D12, 1280x720, `review_warp_visual_probe.gd`).** `docs/art/warp_20261205/warp_{aufladen_04,aufladen_12,sprung_50,ankunft,reduziert_04,reduziert_50}_zoom3x.jpg` (3x-Zoom, JPG Qualitaet 85), Vergleichsblatt `warp_vergleich_vorlage_nativ.jpg` (Vorlage, Gesamtansicht, alle Phasen, Vorher-Stand) und Bildfolgen `warp_bewegung_{aufladen,sprung,ankunft}.gif`. Selbst angesehen: keine weissen oder pinken Flaechen; Schiffsmarke, Schiffsname, Heimat-Schild und Warptext liegen ueber dem Effekt.

**Abweichungen zur Vorlage (ehrlich).** Die Huelle ist gerade und folgt nicht der Kurskruemmung; die Vorlage zeigt einen langen, geschwungenen Schweif ueber das halbe Bild. Im Spiel ist sie mit 230-460 px deutlich kuerzer und wegen normaler statt additiver Mischung weniger leuchtend; auf dem warmen Nebelhintergrund wirkt das Cyan matter. In der Gesamtansicht ist der Effekt klein. Die Goldstreifen sind als bewegte Striche angelegt und weniger fein als die Linien der Vorlage. Ein interaktiver Spieltest und eine GPU-Messung mit vielen Schiffen sind nicht erfolgt.

**Pruefung.** `review_warp_wake_verifier` 24/0 (neu gefasst: Drehung mit der Flugrichtung, Aufbau nur am Schweif, UV-Fluss nach hinten, Phasen, reduzierte Bewegung zeitunabhaengig, kein Blitz bei reduzierter Bewegung, Texturen ladbar und wiederholend), `star_map_o9_verifier` 222/0 (darin I5-Warpblase und Stapel-/Textfreiheit).

## Revision 05.12.2026, Runde 3: klein, eng, schick; Schiffsmarke als Modell-Draufsicht
Nutzerbefund: Der Effekt "muss schick sein, braucht nicht zu gross sein"; "das ist etwas vorne an der Blase" (Bug ragte weit vor das Schiff). Die Schiffsmarke soll das echte Entermesser zeigen.

**Huelle eng ums Schiff.** Drei Vierecke statt Huelle nach Vorlagenproportion: weich einblendendes Schweifende, Schweif bis zur Schiffsmitte, knapper Bug. Der Bug der Vorlage (ab `WARP_SHIP_U` 0,767 bis zur Spitze) wird auf `WARP_FRONT_PX` = halbe Markenhoehe + 8 px (24 px) gestaucht, so dass die Blase die Nase nur knapp umschliesst; `WARP_NOSE_V_SHIFT` -0,13 setzt die Linsenspitze der Vorlage (v 0,37) auf die Mittelachse. Halbe Breite 25 px (Rumpf 16 px), Schweif 120 px statt 230-460 px; Baender, Glut (22 px) und Funken (4 px) entsprechend kleiner. Der Warp sitzt jetzt auf der Markenmitte aus `_ship_mark_centers()` (Versatz 10/-10 im Raum) statt daneben.

**Schiffsmarke je Typ.** `cutlass_01.glb` (SHA-256 21484195…6daf) mit Blender 5.1 orthografisch von oben gerendert (`tools/render_starmap_ship_topview.py`: Eevee, transparent, warmes Licht von links oben, kuehle Umgebung nach Stilguide), auf 49x64 px zugeschnitten: `art/starmap_ships_20261205/cutlass_01_draufsicht.png` (Status: integrierte Variante). `star_map_canvas.gd` ordnet Typ -> Bild ueber `SHIP_TOP_SPRITES`; unbekannte oder fehlende Typen fallen auf `SHIP_DEFAULT_MODEL` (cutlass). `star_map_screen.gd` reicht `craft.model_id` per `set_ship_models` durch. Unterwegs wird die Draufsicht in Flugrichtung gedreht, 32 px hoch, mit dunkler 1-px-Kontur fuer Lesbarkeit auf hellem Nebel; an Orten bleibt die bisherige Marke. Weitere Typen: Bild rendern, Eintrag in `SHIP_TOP_SPRITES`.

**Belege neu.** Die Bildprobe spult die Reise per `advance` wirklich vor (vorher stand das Schiff am Startort unter dem Heimat-Schild). Vergleichsblatt mit 140-px-Ausschnitten um das Schiff, GIFs ebenso. Hinweis: Das weisse Sechseck links neben dem Schiff in manchen Bildern ist die bestehende Umrandung der aktuellen Routenzelle (`_draw_route`), nicht Teil des Effekts.

**Abweichungen.** Bewusst deutlich kleiner und kuerzer als die Vorlage; gerade statt kursgekruemmt. Kein interaktiver Spieltest, keine GPU-Messung mit vielen Schiffen.

**Pruefung.** `review_warp_wake_verifier` 28/0 (zusaetzlich: Bug knapp vor der Nase, Huelle eng, Schweif kurz, Draufsicht ladbar und hochkant, Typ-Rueckfall), `star_map_o9_verifier` 222/0.

## Revision 05.12.2026, Runde 4: Vorlagenproportion etwas kleiner, Schiff im vorderen Viertel, Richtung entlang der Kurslinie
Nutzerpraezisierung (ersetzt "eng ums Schiff" aus Runde 3): "Das Geflacker und die Laenge, so passt es schon insgesamt. Skaliert musst du das ein bisschen kleiner, und das Raumschiff muss so im vorderen Viertel sitzen, von der Spitze aus." Dazu Befund des Dirigenten: Der Schweif zeigte schraeg vom Kurs weg.

**Ursache Richtung.** Die Richtung kam aus dem Kurswinkel `heading` (Karteneinheiten) mal Neigung. Die gezeichnete Kurslinie laeuft aber durch `map_to_screen` samt Anzeige-Spreizung; deren Verzerrung fehlte im Winkel. Neu: `route_screen_direction(route)` nimmt im Quantumflug zwei nahe Punkte der Routenkurve (Fortschritt +-0,01) durch `map_to_screen`; ohne Route bleibt der Kurswinkel als Rueckfall. Die Warpblase und die gedrehte Schiffsmarke nutzen dieselbe Richtung.

**Proportion.** Blase wieder in der Proportion der Vorlage (Hoehe/Laenge 226/1024, Verbreiterung 1,7), Gesamtlaenge `WARP_LENGTH_PER_RADIUS` 3,6 x Blasenradius (Vorstand 78a880878: rund 5,2, also etwa 0,7-fach). Das Schiff sitzt am Schiffsanker der Vorlage (`WARP_SHIP_U` 0,767): 23 % der Laenge von der Spitze, Spitze knapp vor dem Schiff, Grossteil dahinter. Flackern (Puls, UV-Fluss, Funken) unveraendert; Triebwerksglut skaliert mit der Breite. Entermesser-Draufsicht aus Runde 3 bleibt.

**Pruefung.** `review_warp_wake_verifier` 30/0 (neu: Schiff im vorderen Viertel, Breite in Vorlagenproportion, Richtung folgt der Kurslinie, Rueckfall Kurswinkel), `star_map_o9_verifier` 222/0. Belege neu, Ausschnitte 240 px.
