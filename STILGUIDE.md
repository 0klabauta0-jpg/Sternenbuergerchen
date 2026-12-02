# Sternenbürgerchen · Stilguide für Spielgrafik

**Produktionsrichtung vom 2. Dezember 2026.** Gemalte Frontier auf einfachen, gut lesbaren 3D-Formen. Im Einsatz soll man zuerst den Ort, dann den Auftrag und die eigene Mannschaft erkennen. Fels darf kantig sein. Bei Helm, Tank und Triebwerksgehäuse soll Licht über eine gekrümmte Oberfläche laufen können. Für Codex, Claude, Tripo-Vorlagen und Blender-Arbeit gilt dieselbe Bildauswahl.

## Welche Vorlage wofür gilt

| Bereich | Björns Urteil | Anwendung |
|---|---|---|
| [Absturzregion mit Lager und Landepad](docs/art/frontier_20261202/karte.png) | Bevorzugte Bildwirkung für die Karte; der gemalte Charakter gefällt. | Wrack links, Lager rechts und Landepad sind schon aus der Übersicht unterscheidbar. Ruhige Wege durch größere Felsmassen führen. Das Bild ist eine freie Komposition zur [vorhandenen Karte](maps/satellite_crash_site.json). |
| [Erster Trupp mit HUD](docs/art/frontier_20261202/hud-alt.png) | Wirkt überzeichnet. | Trupp auf Spielmaßstab bringen. Leuchtkraft, Strichstärke und Porträtfläche zurücknehmen. Auftrag und Auswahl bleiben lesbar. Das Layout richtet sich weiterhin nach dem aktiven HUD. |
| [Erster Polisar-Hangar](docs/art/frontier_20261202/dock-alt.png) | Schiff und Umgebung wirken zu facettiert. | Große Flächen behalten, an Rundungen die Normalen glätten und markanten Kanten eine schmale Fase geben. Arbeitslicht gehört an Schleuse, Steg und Anschluss. |
| [Rüstungstafel mit drei Fassungen](docs/art/frontier_20261202/ruestungsvergleich.png) | **Mitte ist das Materialziel.** Rechts erscheint in Serie realistisch erreichbar. Links gefällt als Nahdetail, der Aufwand wäre für den ganzen Satz hoch. | In Serie mit der rechten Einfachheit beginnen. Für die Mitte zuerst das Material auf dem bestehenden Rig verbessern. Die vier Rüstungsstufen behalten ihre eigenen Silhouetten. |

**Neue 2D-Vorschläge zur Sichtung:** [Einsatz mit ruhigem HUD](docs/art/frontier_20261202/einsatz.png) · [Polisar mit gerundeten Triebwerken](docs/art/frontier_20261202/polisar.png) · [neutrale mittlere Rüstung für einen Texturversuch](docs/art/frontier_20261202/ruestung.png). Beim Einsatz zeigt die eingezeichnete Teilroute zur Halle; das Wrack liegt links. Die Rüstung interpretiert Helm und Platten im Detail neu. Für die vorhandene Geometrie zählt die [Modellvorschau, dritte Figur von links](docs/art/frontier_20261202/modellvorschau.png). Die Bilder belegen weder ein integriertes Modell noch eine Bildzeit. [Prompts, Eingabebilder und Prüfsummen](docs/art/frontier_20261202/bildquellen.json)

## Farb- und Materialentscheidungen

sRGB-Startfarben für neue Vorlagen. Vorhandene Team-, Ressourcen- und Statusfarben behalten ihre fachliche Bedeutung.

| Farbe | Wert | Anwendung |
|---|---|---|
| Knochenweiß | `#DBCAAA` | Große lackierte Platten, Außenwände und Schiffshülle |
| Petrol | `#365C62` | Zusammenhängende Dach-, Geräte- und Rumpfflächen |
| Graphit | `#293539` | Gelenke, Dichtungen, Visierrahmen und tiefe Fugen |
| Rostsand / Sandlicht | `#B86543` / `#E5B77D` | Felsmasse und helle Oberkanten, sparsame Staubablagerungen |
| Schieferpflaume | `#655965` | Kühle Farbabstufung in entfernten Felswänden |
| Signalocker | `#E9A43C` | Griffe, Wartungsanschlüsse, kleine Schultermarke |
| Auswahlcyan | `#55DBDC` | Dünne Weg- und Auswahlanzeige, nach Lesbarkeit über dem jeweiligen Untergrund |

**Rüstung und Requisiten.** Drei große Helligkeitsgruppen für Platten, Unteranzug und Markierung. Breites mattes Licht auf Lack, schmaler Glanz an Glas, Abrieb an Griffen und Kontaktkanten. Die Teamfläche auf Schulter und Oberarm bleibt durchgehend. Bei einer verkleinerten Figur sollen Helm, Schulterbreite und Bewegungsrichtung zuerst lesbar sein.

**Gelände.** Oberseite, Abbruch und Schuttfuß als zusammenhängende Formen bauen. Eine begehbare Rampe braucht ein durchgehendes Gefälle und ruhigen Boden. Wenige breite gemalte Gesteinsschichten reichen auch für einen kantigen Hügel. Gelände und Kulisse lesen die bestehenden Kartenhöhen und Rampen. [Höhenfeld](scripts/terrain/landscape_height_field.gd) · [Detailstufen](scripts/terrain/landscape_chunk_mesh.gd)

**Polisar und Nachtschicht.** Cockpit und tragende Profile dürfen kantig sein. Zylindrische Tanks und Gondeln brauchen eine runde Außenkontur im vorgesehenen Zoom. Glätten hilft beim Lichtverlauf; für eine sichtbar eckige Außenkante braucht es zusätzliche Segmente. Dieselbe Bemalung funktioniert bei Tag und Nacht, wenn harte Schatten und Lampenreflexe erst durch die Szenenbeleuchtung entstehen. Hintergrundillustrationen dürfen mehr Kleindetails tragen.

## So erhält eine neue Tripo-Sitzung denselben Stil

1. **Für neue Modelle beim Ausgangsbild beginnen.** Pro Objekt eine saubere Einzelansicht mit unmissverständlicher Form, Grundfarben und neutralem Licht erstellen. Innerhalb einer Familie dieselbe Materialvorlage, denselben Stiltext und möglichst dasselbe Generierungsmodell wiederverwenden. Bei einer Kiste zeigt die Objektvorlage eine Kiste. Die Rüstung liefert nur die Materialidee. Tripo unterstützt Varianten aus einer gemeinsamen Referenz. [Bildvorbereitung in Tripo Studio](https://www.tripo3d.ai/product-doc/model-generation/image-preparation)
2. **Bei vorhandener Geometrie den Texturweg nehmen.** Modell in Tripo Studio öffnen, links **Texture** wählen. Als Bild für die erste mittlere Rüstung die [neutrale Einzelvorlage](docs/art/frontier_20261202/ruestung.png) verwenden. Alternativ den Text unten einsetzen. Für Assets, die in Godot bei Tag und Nacht beleuchtet werden, **Remove Lighting** einschalten. **Generate Texture** starten, das Modell drehen und das Ergebnis samt Materialkarten exportieren. Die Einstellung und die verwendete Referenz bei einem guten Ergebnis zum Asset schreiben. [Texture & PBR](https://www.tripo3d.ai/product-doc/module-post-processing/texture-pbr)
3. **Den gelungenen Versuch wiederholbar machen.** Objektvorlage, Materialreferenz, Text, Modellversion und die tatsächlich sichtbaren Texturoptionen zusammen mit der Ergebnis-ID oder dem Export aufheben. Das erklärt den Stil auch nach einem Sitzungswechsel. Eine automatische dauerhafte Stilübernahme aus einer früheren Studio-Sitzung ist in den verlinkten Anleitungen nicht belegt. Bei API-Nutzung kann der Texturauftrag ausdrücklich Text mit einem separaten `style_image` kombinieren. Der Zufallsseed dient der Variantenkontrolle. [Tripo-Texturparameter](https://developers.tripo3d.ai/en/docs/models-texture)

**Falls ihr Agentic Canvas benutzt:** Im Projekt kann ein *AI 3D Lab*-Knoten seinen Auftrag aus dem Gespräch sichern. Den Eingang gegen das nächste Objekt tauschen und **Reuse instruction** wählen. Eine Kopie des Knotens erhält die gesicherten Anweisungen. Das ist ein konkreter Weg, denselben Arbeitsgang für eine Serie zu verwenden. Die frühere Sitzung wurde hier nicht untersucht. [Tripo Agentic Canvas](https://www.tripo3d.ai/product-doc/agentic-canvas/agentic-canvas-guide)

**Text für Tripo – Objektbezeichnung einsetzen**

> Retexture the existing [asset] for a grounded frontier tactics game. Preserve its geometry and functional markings. Group the surface into broad matte warm ivory plates, deep petrol service panels and dark graphite joints. Use small ochre accents on handles or team-marking areas. Gently graduated light across curved forms, restrained contact wear, quiet flat panels. Keep painted surfaces suitable for neutral relighting. Reserve the sharpest highlight for glass.

## Übergabe an Blender und Prüfung in Godot

- Auf einer Kopie die ursprüngliche Figur und einen Texturkandidaten nebeneinanderstellen. Bei einem reinen Materialwechsel Mesh, Rig, UV-Zuordnung, Maßstab, Pivot und Animation übernehmen. Neue Texturen zunächst auf dem bestehenden Modell vergleichen.
- Im **Principled BSDF** Grundfarbe als sRGB anschließen. Rauheit, Metallanteil und Normalen als *Non-Color* einlesen, die Tangentennormalen über einen *Normal Map*-Knoten führen. Beim gepackten glTF-Material liegen Rauheit in G und Metallanteil in B. Eine lackierte Platte erhält einen breiten matten Reflex, blankes Metall oder Glas können einen engeren tragen. Gleiche neutrale Beleuchtung für alle Kandidaten.
- In Godot dieselbe Einheit mit identischer Kamera und Beleuchtung aus Spielentfernung und Nähe vergleichen. Laufpose, Helmrand, Schultermaske und Teamwechsel prüfen. Der [Figurenshader](shaders/personnel_tripo_team.gdshader) verarbeitet die Karten und die Teammaske eigens. Ein neuer UV-Satz braucht eine passende Maske.
- Bei Gelände zuerst denselben Abschnitt mit Rampe, Steilwand und Furche nur neu bemalen. Anschließend eine zweite Variante mit überarbeiteter Außenkontur ansehen. In derselben Kamerafahrt CPU-Zeit für Chunk-Aufbau, Karten-GPU-Zeit, Draw Calls und p95-Bildzeit vergleichen. Eine neue Grundfarbtextur bei gleicher Auflösung und Materialzahl kann die Wirkung stark verändern. Ein Geschwindigkeitsgewinn ist erst durch Messung belegt.

Änderungen an der Stilrichtung gehören hierher. Für Quellen, Modellrevision und native Abnahme gilt der [Grafikreferenz- und Revisionsvertrag](docs/dev/graphics_reference_revision_contract.md). Frühere Wimmelbildaufträge, Kenney-Maßstabsproben und die Bildersammlung dokumentieren einzelne Arbeitsstände.
