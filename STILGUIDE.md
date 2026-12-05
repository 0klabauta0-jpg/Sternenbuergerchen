# Sternenbürgerchen · Stilguide für Spielgrafik

**Produktionsrichtung vom 2. Dezember 2026.** Gemalte Frontier auf einfachen, gut lesbaren 3D-Formen. Im Einsatz soll man zuerst den Ort, dann den Auftrag und die eigene Mannschaft erkennen. Fels darf kantig sein. Bei Helm, Tank und Triebwerksgehäuse soll Licht über eine gekrümmte Oberfläche laufen können. Für Codex, Claude, Tripo-Vorlagen und Blender-Arbeit gilt dieselbe Bildauswahl.

## Außenposten am festen Spielhex bauen

Die Pumpstation ist die Maßstabsreferenz für neue Außenposten. Die freigegebene Fassung verbindet den Homepod über den Gang mit der Werkstatt. Die zwei eingelassenen Pumpen, der Puffertank und die Ansaugung im Bachbett zeigen, wie sich Technik und Gelände aus der Spielkamera lesen.

![Homepod, Werkstatt und Ansaugung auf der Aschental-Karte](docs/art/pumpstation_stil/aschental-start.jpg)

Die aktuelle Aufnahme zeigt Aschental bei Faktor 4,00 mit den gekrümmten Dachhauben und dem gefassten Ansaugfilter. Der Homepod-Eingang liegt auf Hex (−18, 0), der Verbindungsgang folgt der Reihe r = −6. Die Tankstation am Pad misst 5,00 m. Die Leitung verläuft am Übergang unter dem Weg. Björns Bildfreigabe gilt der historischen Vorprobe. [Kartenübersicht](docs/art/pumpstation_stil/aschental-uebersicht.jpg) · [Türfront](docs/art/pumpstation_stil/aschental-tuer.jpg) · [Schritt durch die Tür](docs/art/pumpstation_stil/aschental-tuerschritt.jpg) · [Kartenausschnitt vor dem Einbau](docs/art/pumpstation_stil/aschental-vorher.jpg)

Für die historische Vorprobe in Godot die Pumpstationsszene mit F6 öffnen. Taste 1 zeigt die ganze Anlage, Taste 2 zoomt bei gleichem Fokus eine Stufe hinaus. Bei 1920 × 1080 ergeben sich die Kameragrößen 27,94 und 33,52. [Godot-Szene](scenes/tests/pumpstation_massprobe/Pumpstation.tscn) · [Übersicht](docs/art/pumpstation_stil/spielmassstab-uebersicht.jpg) · [HTML-Stilblatt (Bilder liegen als JPG daneben)](docs/art/pumpstation_stil/stilblatt.html)

1. **Maßstab setzen.** Das Spielhex gibt die Größe vor. Zwei aktuelle Figuren in leichter und mittlerer Rüstung auf Nachbarfelder stellen. Für Figuren, Gebäude und maßstabsabhängige Props gilt der Produktionsfaktor 4,00 auf ihre bisherige Einsatzgröße. Bereits umgerechnete Modelle behalten ihre Größe. Die historische Vorprobe verwendete 3,97077. Der Schritt von dort auf 4,00 beträgt rund 0,74 %. Die Produktion verwendet 1,1632 Welteinheiten pro Meter. Das Hex behält seine bestehenden Abmessungen. Am importierten Homepod die freie Höhe in der Öffnungsmitte vom Innenboden bis zur Unterkante der inneren Zarge messen. Die Sollhöhe beträgt auch nach der Rundung 2,10 m. Die Vorprobe hatte rund 1,18 m lichte Breite.
2. **Eingang am Feld ausrichten.** Am Modell Schwellenmitte und Richtung nach draußen markieren. Beim Setzen den Baukörper so verschieben, dass der Eingang mittig in sein Türhex führt. Figuren müssen vom Vorplatz über die Schwelle ins erste Innenfeld gelangen. Nach Verschieben oder Drehen die Marken mit dem Modell transformieren, die betroffenen Felder neu bestimmen und die Wegsuche auf der Karte wiederholen.
3. **Beide Gangenden verbinden.** An beiden Enden die Mitte der freien Öffnung markieren. Beim Ankoppeln zeigen die Öffnungen zueinander. Die begehbaren Hexzentren bilden durch beide Rahmen eine zusammenhängende Reihe. Aus jeder Richtung einen Weg durch den Gang prüfen und verfolgen, über welche Felder er läuft. An den seitlichen Wandfeldern müssen Bewegung und Sicht gesperrt sein.
4. **Werkstatt und Leitungen setzen.** Die Pumpen stehen hinter der offenen Werkstattfront. Metallflansche fassen den kurzen Anschluss zum Puffertank und den Abgang zur Ansaugung ein. An den importierten Modellen prüfen, ob beide Leitungen an beiden Enden in die vorgesehenen Anschlüsse reichen. Beim Setzen in der Einsatzkarte Arbeitsflächen und Türfelder freihalten. Reale Ausdehnung und Ausrichtung von Tank, Generator, Deckungsobjekten und Rohrstützen mit ihren belegten Feldern und den Laufwegen abgleichen.
5. **Im Spielwinkel vergleichen.** Vier aktuelle Figuren, Bodenhex und Tageslicht wie in der Referenz verwenden. Im Startbild sollen Eingang, Werkstatt und Ansaugsockel gleichzeitig sichtbar sein. Dann bei gleichem Fokus eine Mausradstufe hinauszoomen. Aus beiden Entfernungen müssen Zugang, Pumpenkammer und der Leitungsverlauf bis zum Bachbett erkennbar bleiben.

Die Vorprobe bei 3,97077 bleibt der freigegebene Bildvergleich. Den Weg durch ein neu gesetztes Gebäude in der jeweiligen Einsatzkarte gesondert prüfen. [Maße und Prüfszenen](docs/tasks/HEX_MASSSTAB_3D_WELT_2026_12_02.md) · [Bildherkunft](docs/art/pumpstation_stil/bildquellen.json)

## Geländestil für die Pumpstation · Gemalte Frontier

In der Spielansicht erkennt man zuerst die helle Kiesrinne, den Außenposten und die großen Sandsteinplateaus. Beim Heranzoomen kommen die kleineren Bruchsteine, niedrigen Pflanzen und Wartungsstellen hinzu. Fables Aufnahme gibt die Form der Hügelkanten vor. Die eigene Pumpstation gibt die Verteilung der Deckung und das Maß der Details vor. [Beide Bildreferenzen](docs/art/pumpstation_stil/referenzen.jpg) · [HTML-Stilblatt mit Bildvergleich und Arbeitsvorlagen](docs/art/pumpstation_stil/stilblatt.html)

**Kantenlicht nach Sichtbarkeit.** Im Damm-Bild trägt die dunkle Stirnfläche vorn die lesbare Höhe. An der abgewandten Oberkante trifft fast gleich heller Sand auf Fels. Dort setzt ein schmaler, warmer und stellenweise unterbrochener Abrieb die Kontur ab. Zur ebenen Fläche läuft er aus. In Blender die Kappenlippe und ihre Ausrichtung als Grundlage verwenden, in Godot am tatsächlichen Stufenbruch maskieren. In der Spielkamera eine vordere und eine hintere Kante bei gleichem Licht vergleichen. [Detail aus der Damm-Referenz](docs/art/pumpstation_stil/kantenreferenz.jpg)

![Pumpstation in Godot aus der taktischen Kamera](docs/art/pumpstation_stil/spielwinkel.jpg)

| Element | Beim Bauen und Bemalen beachten |
|---|---|
| Plateau und Hang | Eine zusammenhängende, matte Deckfläche bekommt wenige breite Absätze. Das warme Licht liegt auf der oberen Bruchkante, die rostrote Stirnfläche darunter trägt die dunklere Schicht. Wo die Bank endet, taucht sie in den Boden ein oder bricht in wenige Platten auseinander. Links oberhalb der Basis biegt die Stirn einer einzelnen Felsnase in eine zurücklaufende Flanke um. |
| Bachbett und Zufahrt | Der helle Kies zieht sich beidseits der Station durch die Karte. Seine Breite folgt Uferbögen und Furten. Fahrspuren lösen sich am Übergang in Kies auf. Niedrige Felsplatten, Staub und Geröll vermitteln zwischen Ufer und Hochfläche. |
| Steine und Deckung | Eine größere gebrochene Platte gibt jeder Gruppe die Richtung. Kleinere Splitter lagern sich am Fuß oder in einer geschützten Mulde ab. Oberseite, warme Abbruchfläche und schmale Schattenfuge teilen die Palette des benachbarten Hangs. Freie Lücken machen den nächsten Durchgang im Spielwinkel erkennbar. |
| Vegetation | Kleine Gruppen aus gedämpftem Salbeigrün und trockenen Gräsern an Leeseiten, in Spalten und am Rand des Kieses. Dichte, Höhe und Abstand innerhalb einer Gruppe wechseln. Die Halme haben sichtbaren Bodenkontakt. Offene Kies- und Sandflächen halten die Umrisse der Felsen frei. |
| Außenposten und Material | Knochenweiße Seiten, ruhige petrolfarbene Dachfelder und kleine ockerfarbene Wartungsmarkierungen geben der Station einen eigenen Helligkeits- und Farbschwerpunkt. Gelände und lackiertes Metall reagieren matt auf das gemeinsame Licht. Fenster dürfen gezielt spiegeln. |

### Formprobe für den Nordwesthang

![Links die Parallelbänke der ersten Fable-Probe, rechts die gegliederte Felsmasse der Zielaufnahme](docs/art/pumpstation_stil/felsmassen-grundriss.jpg)

**Grundriss vor Schichtung.** Links oberhalb des Homepods springt eine breite Felsnase ins Tal. Ihre Stirn dreht um eine gut sichtbare Ecke in eine zurücklaufende Seitenwand. Daran schließt ein sandiger Einschnitt an. Auf dessen anderer Seite beginnt ein zurückversetztes, leicht anders gedrehtes Plateau. Eine niedrigere Bank begleitet einen Teil der Hauptmasse und läuft auf halber Strecke im Hang aus. So hat jede Masse im Bild einen Anfang, eine Flanke und ein Ende.

**Höhe und Kantenlicht.** Vom Talboden zur Plateauoberkante wurden in mehreren nördlichen Querschnitten der Pumpstationsvorlage rund 6 bis 7,7 m gemessen. Das ist das gesamte Relief am jeweiligen Schnitt. Bankzahl und einzelne Wandhöhen dürfen entlang der Felsmasse wechseln. Der helle Abrieb sitzt oben auf der sichtbaren Kappenlippe. Er setzt an einzelnen Brüchen aus und bleibt schmal genug, dass im weiten Bild zuerst die Felsform auffällt. Vorn trägt die dunkle Stirnfläche die Höhe.

**Kies und Deckung im späteren Detailpass.** Für hellen, warmen Kies liegt ein Bildwert unter dem Referenzlicht bei ungefähr #D2AA97 (sRGB der fertigen Aufnahme). In einer Gruppe kann eine Hauptplatte 3–5 m breit sein. Am nächsten Uferbogen wechselt die Form zu einem versetzten Plattenpaar oder einem einzelnen Kopf mit Splittern. Zwischen solchen Gruppen darf ein ganzer Uferabschnitt offen bleiben. Grün im Schutz der Platte zu einer sichtbaren Silhouette bündeln und auch bei Spielgröße 26,40 prüfen.

**Erste Abnahme bei 31,68.** Die eigene Godot-Szene zunächst mit Felsmassen, Talboden, Bachbett, Station, drei Figuren und Hexfeld aufnehmen. Lose Steine, Geröll und sämtliche Pflanzen ausblenden. Bei gleicher Kamera und Beleuchtung muss man schon im verkleinerten Bild die Stirn, ihre zurücklaufende Flanke, den Einschnitt und das Ende der kurzen Unterbank zeigen können. Wiederholt sich eine Kante über die ganze Bildbreite in parallelen Bändern, den Grundriss überarbeiten. Erst nach dieser Formprobe den Detailpass beurteilen.

<details>
<summary>Vollständiger Fable-Prompt für die Formprobe</summary>

```text
Baue in Godot 4.6.2 eine Formprobe für den Sandsteinhang hinter der Pumpstation. Ich möchte auf einem einzigen Bild bei Zoom 31,68 beurteilen können, ob die Felsmassen schon durch ihren Grundriss und ihre Höhe lesbar sind.

Arbeitsbasis und Vorlagen
Arbeite in deinem Projekt C:/Users/bjoer/Pictures/Sternenbürger/Fable-Pumpstation-Stilprobe-20261202. Lege für diese Variante eine eigene startbare Szene an und erhalte die vorige Stilprobe. Lies zuerst beide Guides:
• C:/dev/SternenBuergerchen/STILGUIDE.md → „Formprobe für den Nordwesthang“
• C:/dev/SternenBuergerchen/docs/art/pumpstation_stil/stilblatt.html → „Felsmassen“
Das Zielbild ist C:/dev/SternenBuergerchen/docs/art/pumpstation_stil/spielwinkel.jpg. Vergleiche besonders den Bereich links oberhalb des Homepods. Nutze das Zielbild als Sichtreferenz und baue die Felsgeometrie selbst.

Sichtbarer Umfang
Zeige die zusammenhängenden Felskörper, Talboden und trockenes Bachbett. Die vorhandene Pumpstation samt Rohrleitung, Ansaugpunkt, drei aktuellen Figuren und Hexfeld bleibt als Größen- und Positionsreferenz sichtbar. Blende alle losen Steine, Geröllinstanzen, Steinhäufchen, Büsche, Gräser und sonstigen Pflanzen aus, auch geerbte Details am Bach und auf den Plateaus. Das Bachbett behält sein Bodenmaterial. Neue Requisiten oder Bodendetails gehören erst in einen späteren Durchgang.

Form des Nordwesthangs
Beginne im Grundriss. Links oberhalb des Homepods springt eine breite, kantig gebrochene Felsnase ins Tal. Aus der Spielkamera sieht man ihre Stirn und die Seitenwand, die wieder in den Hang zurückläuft. Neben dieser Flanke öffnet sich ein sandiger Einschnitt, in den der Blick hineinreicht. Dahinter setzt ein zweites Plateau zurückversetzt und leicht anders gedreht an. Unter einem Teil des größten Plateaus tritt eine niedrigere Bank hervor. Sie endet auf halbem Weg wieder im Hang. Gib den Körpern unterschiedlich breite Deckflächen. Vermeide drei parallel versetzte Stufen, die derselben Grundlinie über die ganze Bildbreite folgen. Mehr Wandhöhe allein löst diese Aufgabe nicht. Als Anhaltspunkt für diese Szene beträgt das gesamte gemessene Relief in mehreren nördlichen Referenzquerschnitten rund 6 bis 7,7 m vom Talboden bis zur Oberkante.

Material und Licht
Matte, ruhige Deckflächen in warmem Sandsteinocker. Die zur Kamera sichtbare Stirn ist rostrot und dunkler. Am abgewandten Abbruch liegt ein schmaler, unterbrochener Sandlichtsaum auf der obersten sichtbaren Deckfläche. Er läuft aus, wo der Fels im Sand verschwindet. Nutze das vorhandene Tageslicht. Die Form muss auch dort verständlich sein, wo der Saum aussetzt.

Kamera und Aufnahme
Übernimm den Kamerapfad aus Fable/Fotos.gd deiner bisherigen Probe und verwende ausschließlich die Stufe host.set_wheel(2). Das ist die Spielgröße 31,68. Der Aufnahmehelfer übernimmt die Umrechnung in die orthografische Kameragröße des Meter-Labors. Fokus (−0,2 / 0,3 / 2,8), Azimut 45°, effektive Elevation rund 35,1°, Auflösung 1920 × 1080. Halte Licht, Figurenpose und Bildausschnitt für den Vergleich fest. Prüfe Homepod, Werkstatttor und Ansaugpunkt gegen die bisherigen Bildanker bei ungefähr (915, 462), (1041, 567) und (872, 614) Pixeln.

Abgabe
Rendere genau ein natives Godot-PNG ohne Editoroberfläche: bilder/Fable-Pumpstation-Felsmassen-Zoom2.png. Zeige mir dieses Bild und nenne den Pfad zur startbaren Szene. Prüfe vor der Abgabe in verkleinerter Ansicht: Kann ich mit dem Auge von der Stirn um die Ecke zur Seitenwand folgen, in den Einschnitt sehen und das Ende der kurzen Unterbank zeigen? Wenn die drei Formen noch zu parallelen Streifen verschmelzen, überarbeite zuerst den Grundriss und rendere denselben Blick erneut. Mit diesem Bild endet der Auftrag.
```

</details>

**Vom Referenzbild ins Spiel.** Für einen Tripo-Fels einen Ausschnitt mit Oberseite, Stirnfläche und Bruchfuß als Form- und Farbreferenz mitgeben. In Blender die Silhouette aus der Spielkamera ansehen und die untere Gesteinsschicht in den Hang setzen. Bei einer Texturrevision die gleiche Grundfarbe unter neutralem Licht prüfen. In Godot denselben Fokus bei Startzoom, einer und zwei Mausradstufen vergleichen. Hexfeld und aktuelle Figuren einschalten. Auch klein sollen Klippenkante, Ufer, Deckungsgruppe und Weglücke auf Anhieb auseinanderzuhalten sein. Die native Pumpstationsstudie ist die visuelle Referenz für kommende Assets. [Vergleich](docs/art/pumpstation_stil/vergleich.jpg) · [Bildherkunft](docs/art/pumpstation_stil/bildquellen.json)

**Dieselbe Aufnahme wiederholen.** Im lokalen Godot-Projekt `Frontier-Labor-20261202/Pumpstation` die Szene `res://Stilbild/Station.tscn` öffnen. Taste **1** ruft den Startblick auf, **3** dieselbe Ansicht zwei Mausradstufen weiter. **G** schaltet das Hexfeld. Für den direkten Vergleich ist der Fokus bei (−0,2 / 0,3 / 2,8), die Projektion orthografisch, der Azimut 45° und die effektive Elevation rund 35°. Der Aufnahmehelfer `res://Stilbild/Fotos.gd` hält die drei Figuren in derselben Pose und schreibt die PNGs in `res://bilder/`. Die [Startansicht](docs/art/pumpstation_stil/startblick.jpg) ergänzt das Übersichtsbild oben.

Das [Geländebild aus dem Labor](docs/art/pumpstation_stil/spielwinkel.jpg) ist die verbindliche Bildreferenz für die breiten Felsmassen, das helle Bachbett, die Materialkontraste und das Licht. In Aschental stammen Gelände, Materialien und Licht aus dieser wiederhergestellten Quelle. Der native Vergleich verwendet denselben Fokus und Winkel bei 1920 × 1080. Die Kamera blickt aus 45° Azimut und 35,1° Elevation auf die Pumpstation. Ihre orthografische Größe beträgt 126,72 Spieleinheiten. [Aktive Karte](docs/art/pumpstation_stil/aschental-referenzblick.jpg) · [Karte vor der Geländeübernahme](docs/art/pumpstation_stil/aschental-vor-referenzgelaende.jpg) · [Spielweg und Kartenabdeckung](docs/tasks/ASCHENTAL_REFERENZLANDSCHAFT_2026_12_03.md)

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
