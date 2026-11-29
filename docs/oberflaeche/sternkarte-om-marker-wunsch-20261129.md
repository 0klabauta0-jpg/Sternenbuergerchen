# Sternkarte: OM-Marker und Orte – Björns Wunsch (29.11.2026)

Gehört zu Entwurf **E4** und Paket **O9** (Sternkarte) des Arbeitsplans Oberfläche.

## Björns Worte (zusammengefasst)
1. Die OM-Marker stehen heute **neben** dem Planeten. Schöner: OM-Marker **größer und durchscheinend**, der Planet sitzt **darin**. Klick auf den Planeten führt dann klar erst zu diesem OM.
2. Im Weltall stehen noch Marker, die eigentlich zu einem Planeten gehören.
3. Regel: **Marker auf der Sternkarte sind immer die Karten selbst** (OM, Planetenkarte). Die **Orte** (Ziel eines Auftrags, Handel usw.) liegen **in** diesen Karten und werden erst dort gezeigt.

## Heute im Code (`scripts/ui/star_map_canvas.gd`, main cdbca1c22)
- `_draw_orbit_markers()` (Z. 795): je OM ein deckendes Sechseck (`0d2935`) mit Rand und „OM“ in 9 px, in einer eigenen Rasterzelle **neben** dem Körper (`_orbit_by_hex`, `_orbit_marker_polygon`, Mindestradius `MIN_ORBIT_RADIUS_PX`). Klick über `orbit_marker_at()` (Z. 419).
- Ortsmarker (Z. 643–655): Sechseck auf der Oberfläche des Körpers (`_location_marker_polygon`, `surface_location_id` 1:1 je Körper), Auftrags-„!“ darüber, Namensschild rechts (`get_location_labels`).
- Orte ohne Körper stehen frei im All (`_site_centers`, Z. 1027) – das sind die „Marker, die eigentlich zu einem Planeten gehören“.
- Heimatbasis hat ein eigenes Schild (`_draw_home_marker`).

## Folgerung für E4/O9 (Vorschlag, noch nicht entschieden)
- Ein Marker je **Karte**: großes, durchscheinendes Sechseck (Füllung `TEAL` mit niedriger Deckkraft, Rand `LINE`/`TEAL`; eigenes Schiff dort oder Ziel: `AMBER`), Planet mittig darin. Kein „OM“-Schriftzeichen mehr, sondern Name der Karte als Schild (O9: Ortsschilder am Planeten mit Güterzeichen).
- Klick auf Planet = Klick auf seinen OM-Marker (eine Trefferfläche, nicht zwei).
- Orte (Auftrag, Handel, Heimatbasis) nicht mehr als eigene Marker im All; auf der Sternkarte höchstens als **Abzeichen** am Kartenmarker (z. B. „1 Auftrag“, Güterzeichen). Die Orte selbst zeigt die Karte (OM bzw. Planet), wenn man hineingeht.
- Freie Orte im All: jedem eine Karte zuordnen (dem OM des nächsten Körpers oder einer eigenen Karte). **Offen:** ob die Daten jedem Ort schon eine Karte zuweisen – die Oberfläche zeigt nur Zustand und rechnet die Zuordnung nicht selbst (AGENTS.md). Fehlt sie, braucht es zuerst einen Datenschritt.
- Prüfer mit Pixelmaßen der Sternkarte (`MIN_ORBIT_RADIUS_PX`, `MIN_LOCATION_DIAMETER_PX`, Klickflächen, Schild-Lagen) laut Prüfer-Inventur O0 bewusst anpassen.
