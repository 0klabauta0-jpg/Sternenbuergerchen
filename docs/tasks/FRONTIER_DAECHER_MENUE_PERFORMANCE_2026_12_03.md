# Dachrevision und Prüfung von Menü und Performance

Björn hat die Runddächer des Kartenstands `4ed2b92ce` beanstandet. Die Laufzeit verwendete darübergelegte Verfahrensdächer. Im Grafiklabor liegen für den Homepod und die drei Stationsdächer gestaltete, native Vergleichskandidaten mit passend gesetzten Dachkanten, Fugen und Wartungsbauteilen. Die Dachrevision übernimmt deren sichtbare Form und Oberfläche in die Produktion. Tür, Werkstattzugang, Grundrisse und Dachabschaltung sind am vorhandenen Spielpfad zu prüfen. Für dieselben Homepod- und Lagerhausmodelle auf anderen Feldkarten gilt derselbe Dachstand.

Die Prüfung geht über den normalen Menüpfad und dokumentiert sichtbare Fehler mit ihrem reproduzierbaren Weg. Gemessen werden die Kartenansicht und der Spielstart unter dokumentierten Bedingungen, mit Auflösung, Kameragröße und Renderzeit als getrennten Größen. Die Messung dient der Bestandsaufnahme. Neue Bedienkonzepte und Änderungen der Darstellungsqualität sind außerhalb dieser Runde.

Grundlagen sind der [Stilguide](../../STILGUIDE.md), die [Aschental-Übernahme](ASCHENTAL_REFERENZLANDSCHAFT_2026_12_03.md), der [Grafikreferenzvertrag](../dev/graphics_reference_revision_contract.md) und der [Geländevertrag](../dev/terrain_truth_visual_audit_contract.md). Der technische Vergleich verwendet identische Kameras für den bisherigen Stand und die Dachrevision. Die Gestaltung bleibt zur Sichtung durch Björn.

## Dachmodelle

Gang und Kreuzung hatten ihre Labor-Meshes bereits unter aufgesetzten Hauben. Das frühere Homepod-Dach hatte keine sichtbare Wartungskassette in der vom Nutzer gewünschten Ausführung. Die Produktion setzt die Original-Meshes direkt an die vorhandenen Dachknoten. Werkstatt und Torsturz verwenden den Lackatlas der Werkstattschale. Der Homepod in Aschental hat zwei örtliche Ausschnitte an der Unterkante. Die getrennte Dachgeometrie übernimmt den Atlas aus dem unveränderten Labor-GLB. Die Original-GLBs und editierbare Quellen liegen mit [Herkunft und Prüfsummen](../../art/frontier_reference_roofs/herkunft.json) im Projekt.

Die Innenhöhe der Homepod-Tür beträgt in der Prüfung 2,100153 m. Die Prüfungen umfassen die Passagen in beiden Richtungen, eine benachbarte geschlossene Wand und das Ausblenden des Dachs beim Eintritt einer eigenen Figur. Der Aschental-Nativlauf blieb fehlerfrei. 125 Requisiten- und 125 Deckprüfungen sowie 195 Innenraumprüfungen bestanden. Bildvergleich `Aschental-Dach-Vorher.png` und `Aschental-28.png` aus identischer Kamera. `Aschental-Tuerschritt.png` zeigt den Schritt in den geöffneten Homepod. Kestrel, Windbruch, Relaisgrat und GM01 sind mit ihren tatsächlichen Kartenprofilen aufgenommen.

## Menü

Der isolierte Menüablauf bestand 26 von 26 Prüfungen. Einstellungen öffnen und verlassen, eine Kampagne starten, über Esc speichern, zum Hauptmenü zurückkehren und denselben Checkpoint mit zwei Figuren fortsetzen. Zwei Läufe ohne Grafik lagen bei 42,5–42,8 s für „Neu“ und 53,5 s für „Fortsetzen“. Der längste protokollierte Abschnitt war die Basisinitialisierung. Auf der Maschine liefen zeitweise weitere Tests. Der native Einstieg in GM01 bestand 42 von 42 Prüfungen über Anflug, Landung und einen tatsächlich erteilten GO-Befehl. Die GM01-Variante erreichte das erste Basisbild in einem nativen Lauf nach 23,7 s.

Zwei ältere Prüfer melden insgesamt fünf Abweichungen. Das Charakterblatt verwendet übersetzte Feldnamen und Punktleisten. Der alte Test verlangt andere Texte und ProgressBars. Der Szenenbookmark-Prüfer erwartet eine Testszene, die im Projekt fehlt. Der reguläre Menüablauf verwendete echte Checkpoints und bestand.

## Native Performance

Godot 4.6.2 `71f334935`, Windows, Ryzen 7 7800X3D, RTX 4070 Ti SUPER, Forward+ Vulkan, 1920 × 1080. Je 100 Stichproben nach 24 Aufwärmframes pro Phase, VSync an. Die Außenkarten sind stationäre native Ansichten. Die GM01-Phasen stammen aus dem normalen Startpfad mit regulärem Transport und Trupp. CPU-Renderzeit und GPU-Renderzeit stammen aus den jeweiligen Viewport-Timern. Die Zeit bis `frame_post_draw` umfasst weitere Arbeit und kann auf Systemlast reagieren. Angaben pro Phase sind Median und p95 in Millisekunden.

| Ansicht | GPU | CPU-Rendering | Bis zum gezeichneten Frame |
| --- | ---: | ---: | ---: |
| Aschental, normale Ansicht | 2,21 / 2,58 | 0,47 / 0,60 | 2,90 / 8,16 |
| Aschental, Weitblick mit bekanntem Gelände und Sichtnebel | 4,90 / 5,24 | 1,79 / 2,49 | 8,75 / 10,41 |
| Aschental, Referenzblick mit ausgeschaltetem Sichtnebel | 5,83 / 6,20 | 0,75 / 1,12 | 6,48 / 7,32 |
| Kestrel | 2,52 / 4,50 | 0,86 / 1,20 | 3,16 / 11,03 |
| Windbruch | 2,67 / 3,69 | 0,66 / 1,08 | 3,76 / 13,42 |
| Relaisgrat | 2,77 / 3,52 | 0,62 / 0,80 | 3,20 / 10,76 |
| GM01, Kartenansicht | 1,44 / 4,72 | 0,80 / 1,03 | 1,99 / 5,96 |
| Heimathafen, Basisansicht | 1,39 / 3,32 | 0,38 / 0,58 | 1,84 / 3,81 |
| Hauptmenü | 0,07 / 0,08 | 0,04 / 0,06 | 0,52 / 1,19 |
| GM01, erste Einsatzansicht | 0,95 / 0,96 | 1,05 / 1,68 | 10,64 / 28,55 |
| GM01, abgesetzter Trupp | 6,55 / 11,75 | 1,05 / 1,49 | 68,93 / 232,73 |
| GM01, Bewegung nach GO | 4,03 / 18,35 | 1,17 / 1,59 | 152,25 / 348,29 |

Im weiten Aschental-Referenzblick sank der Zähler sichtbarer Primitive von 3,92 auf 1,81 Millionen, als die Außenkacheln für eine Diagnose ausgeblendet wurden. Ohne Gitter waren es 3,46 Millionen. Die Ausblendungen dienten der Attribution. Die normalen Kartenansichten und Grafikeinstellungen blieben im Lauf aktiv. Der große Geometriezähler im Fotomodus beschreibt einen anderen Renderpfad als der reguläre Einsatz mit Sichtnebel.

Die nativen PNGs, Messreihen und Laufskripte liegen unter `Pictures/Sternenbuergerchen-Dach-Menue-Performance-20261203`. `Aussenkarten-Messreihen.json` und `Menue-und-GM01-Messreihen.json` enthalten die Rohdaten. Die Basisinitialisierung dominiert die gemessene Ladezeit. Ihre Anteile für Einlesen, Navigation, Szenenaufbau und erste Render-Uploads sind in dieser Stichprobe noch offen.

Die zweite native GM01-Runde bestand erneut 42 Prüfungen. Die Folgeprobe beobachtete 100 normale `process_frame`-Intervalle pro Phase ohne zusätzliche Neuzeichnungsanforderung pro Stichprobe. Nach GO lag die Bildzeit bei **125,95 ms im Median und 349,08 ms beim p95**. Die beiden Render-Timer lagen beim p95 bei 4,27 ms (GPU) und 1,99 ms (CPU-Renderer). Im Median holte Godot acht Physiktakte pro Bild nach. Der Engpass liegt in dieser Phase überwiegend außerhalb des gemessenen Renderers. Welches Spielsystem den Zeitblock verursacht, ist noch offen. Die Folgeprobe ist in `GM01-Folgeprobe-Messreihen.json` und `GM01-Folgeprobe.log` dokumentiert. Die beiden nativen GM01-Läufe basieren auf derselben Main-Revision `4ed2b92ce` mit der Dachkorrektur.
