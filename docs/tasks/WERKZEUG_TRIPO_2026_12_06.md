# Tripo-Handwerkzeug in drei Farben (06.12.2026)

## Ziel / Problem
In der Werkstatt zeigten Hand-Mining-Tool und Bergungswerkzeug vorläufig eine Kenney-Pistole (`RRR_WERKSTATT_BILDER_2026_12_06.md`). Der Nutzer wünscht ein eigenes 3D-Modell eines pistolenförmigen Handwerkzeugs: „Kann ja gleich aussehen, nur in der Farbe unterscheidbar. Also Medic Tool, Rot, Mining Tool, keine Ahnung, Gelb, Salvage Tool, Blau oder so.“ Die Kenney-Pistole bleibt nur so lange, bis das Modell fertig ist.

## Umfang
- Ein gemeinsames Tripo-Grundmodell, drei Farbvarianten als GLB unter `art/werkzeug_tripo_20261206/`:
  - Rot: Sanität (`werkzeug_sani_01.glb`)
  - Gelb: Mining (`werkzeug_mining_01.glb`)
  - Blau: Bergung (`werkzeug_bergung_01.glb`)
- Werkstatt-Renders in der jeweiligen Farbe. Hand-Mining-Tool zeigt Gelb, Bergungswerkzeug Blau.
- Die Kenney-Pistole wird aus der Werkstatt entfernt (`icon_weapon_gun.png` gelöscht, Render-Job entfernt).

## Nicht-Ziele
- Das rote Sanitätswerkzeug hat keinen Werkstatt-Eintrag. Ob es `waffe_sani_01` (Sanitätsgerät der Figuren) ersetzt, entscheidet der Nutzer nach den Bildern. Bis dahin liegen nur GLB und Render vor.
- Die Werkzeuge werden noch keiner Figur in die Hand gegeben (kein Eintrag in `personnel_tripo_soldiers.json`).
- Der Rucksack bleibt Platzhalter.

## Herkunft und Bildstatus
- Tripo Studio, `tripo_text_to_model`:
  - HD `v3.1-20260211`, Textur `standard` (2K), ohne PBR, `face_limit` 20 000
  - Task `01a24a7e-2939-713b-b738-c448f9dc5120`, Modell `01a24a7f-7501-71aa-99b4-79a20a5aba5c`
  - Idempotenzschlüssel `sternenbuergerchen-werkzeug-pistole-20261206-v1`
  - Kosten laut Tripo-Preisliste 25 Credits (15 Grundmodell + 10 Textur). Das ist der Referenzwert, nicht die Kontoabbuchung.
  - Der erste Versuch wurde angenommen, ohne Fehlversuch und ohne Retexture-Lauf.
- Prompt: „A compact handheld sci-fi utility tool shaped like a chunky pistol, for a grounded frontier tactics game. Not a weapon: instead of a barrel it has a short emitter nozzle with a small round lens at the front. Simple readable shapes: a rounded boxy main housing, an angled pistol grip with ribbed rubber, a trigger with guard, a small battery pack on the underside. The large upper housing shell is one continuous bright saturated green painted panel. Grip, nozzle, trigger and joints are dark graphite. Small warm ivory side plates and a tiny ochre handle accent. Broad matte painted surfaces, restrained wear, gently curved forms, smooth bevelled edges. Single object, side profile clearly readable, neutral lighting.“
- Negativ-Prompt: „gun barrel, magazine, scope, stock, rifle, text, logo, multiple objects, base, stand, pink, magenta“
- Export:
  - Die native GLB nutzt `EXT_meshopt_compression`. Weder Blender 5.1 noch Godot 4.6.2 lesen das. Deshalb kam das Modell als Tripo-Export im FBX-Format (Blender-Profil, Textur eingebettet).
  - Export `01a24a82-f819-7109-8ae8-fd3839f12cd3`, laut Preisliste ohne Credits.
  - Die Quelle liegt in `art/werkzeug_tripo_20261206/quelle/werkzeug_tripo_v1.fbx`. Der Ordner hat eine `.gdignore`, Godot importiert ihn also nicht.
- Varianten: `tools/werkzeug_varianten_blender.py` (Blender 5.1).
  - **Ausrichtung:** Düse nach −Z (glTF), wie bei den Waffen.
  - **Größe:** 0,35 m lang, wie das vorhandene Sanitätsgerät. Maße 0,117 × 0,235 × 0,35 m.
  - **Ursprung:** unten mittig.
  - **Umfärben:** Die grüne Leitfläche (rund 50 % der Textur) wird über den Farbton (80–170°) und die Sättigung freigestellt. Ihr Helligkeitsverlauf bleibt erhalten, nur die Farbe wechselt (sRGB):
    - Rot 0,72/0,16/0,13
    - Gelb 0,90/0,66/0,12
    - Blau 0,15/0,38/0,72
  - **Ausgabe:** GLB ohne Meshopt, Textur als JPEG.
- Godot lagert beim Import je Variante die Grundfarbtextur aus (`werkzeug_*_01_werkzeug_*_basecolor.jpg`). Diese Dateien sind samt `.import` versioniert, damit sie im exe-Paket nicht fehlen (vgl. Figurenvorschau-Fix `537892c6a`).
- Werkstatt-Renders: `tools/werkstatt_symbole_rendern_blender.py`, Jobs `werkzeug_sani|mining|bergung`, Maßstab 0,55.
  - Allein in der Kachel ist das Werkzeug damit gut erkennbar und trotzdem kleiner als das Sturmgewehr (0,55 seiner Breite).
  - Neben einem Gewehr stünde eine Pistole bei rund 0,35.
- Bildstatus: Die Bilder sind native Renders aus dem integrierten Modell, und die Werkstatt-Aufnahme stammt nativ aus Godot (1920 × 1080). Die gestalterische Abnahme durch den Nutzer steht aus.

SHA-256:
- `quelle/werkzeug_tripo_v1.fbx` 3a0b989db3237c90315a317282608e9f338b75ecee102762dc88c3b8a629e10f
- `werkzeug_sani_01.glb` 1ef2fa5303faea2a75a8fa4f38213b444a1137da2ece73dc8614e864bf2f9da6
- `werkzeug_mining_01.glb` 420d6c2855c575f7a8247287732cef4180add69deb2bf36b9931376bcb77f2a4
- `werkzeug_bergung_01.glb` a03a51b2bfcdffa4338d7381ec66981f6d756fbf94b3d9f25c0cbb52c6f1cbe3
- `icon_werkzeug_sani.png` 9cfce9dc310d0f011f6640b6fce8f95a5194f90efa5083710262c31cbe3d9e55
- `icon_werkzeug_mining.png` e69ebf90580cd817f150857841d6dbe8a910c2603600e6cca1ad532bde2d3c57
- `icon_werkzeug_bergung.png` 3a8cf18fe89e71f399d5829abd7ecdd32b5870071377dbe6f462d06ca068b53b

## Relevante Dokumente
`STILGUIDE.md` (Tripo-Ablauf, Palette: Graphit, Knochenweiß, Signalocker), `docs/dev/graphics_reference_revision_contract.md`, `docs/tasks/RRR_WERKSTATT_BILDER_2026_12_06.md`.

## Akzeptanzkriterien
- Drei GLBs mit identischer Form, nur in der Farbe der Leitfläche verschieden. Sie laden in Godot, sind 0,35 m lang auf Z und haben eine Grundfarbtextur.
- Hand-Mining-Tool zeigt das gelbe, Bergungswerkzeug das blaue Werkzeug. Beide Bilder sind unterschiedlich und ohne pinke oder weiße Flächen. Ihre Breite liegt bei 0,45–0,7 der Sturmgewehrbreite.
- Die Kenney-Pistole ist aus der Werkstatt entfernt, der Rucksack bleibt Platzhalter.

## Betroffene Dateien
- neu: `art/werkzeug_tripo_20261206/`
  - drei GLBs, drei Bilder, ausgelagerte Texturen, jeweils mit `.import`
  - `quelle/` mit FBX und `.gdignore`
- neu: `tools/werkzeug_varianten_blender.py`
- `tools/werkstatt_symbole_rendern_blender.py`: Werkzeug-Jobs ergänzt, Kenney-Job entfernt
- `scripts/meta/singleplayer_services_presenter.gd`: `WORKSHOP_RENDERS`
- `scripts/tests/werkstatt_bilder_verifier.gd`: Werkzeugbilder, Farbunterschied, Maßstab, GLB-Prüfung
- gelöscht: `Assets/kenney_space-kit/Models/GLTF format/icon_weapon_gun.png` samt `.import`

## Lokale Prüfung
Siehe `docs/IMPLEMENTATION_STATUS.md`, Abschnitt „Tripo-Handwerkzeug in drei Farben“.

## Risiken / offene Punkte
- In der Werkstattkarte ist das Werkzeug rund 45 px breit, weil schon das Sturmgewehr nur etwa 75 px misst. Größer würde es nur, wenn alle Werkstattbilder größer dargestellt würden.
- Gelb liegt nahe am Signalocker-Akzent hinten am Gehäuse, der Unterschied ist aber erkennbar.
- Die Verwendung des roten Sanitätswerkzeugs ist offen (Nutzerentscheidung).
