# Frontier-Stilguide und Einstieg für Grafikaufgaben

## Ziel und Anlass

Björns Bildurteil vom 02.12.2026 für Gelände, Einsatz-HUD, Polisar und Rüstungen in einen gemeinsamen Produktionsguide übertragen. Der erste Entwurf und seine Bilder lagen im persönlichen Bilderordner. Die historische Wimmelbildvorgabe und ältere Figurenentscheidungen brauchen eine zeitliche Einordnung.

## Umfang und Abnahme

Ein maßgeblicher Guide im Projektstamm, von Codex, Claude und README erreichbar. Bildurteil und neue Vorschläge getrennt kennzeichnen. Eine neutrale Einzelvorlage und einen Textbaustein für Tripo sowie Material- und Sichtprüfung für Blender und Godot liefern. Vorhandene Markdown-Wege auf Auffindbarkeit und widersprüchliche Vorgaben prüfen. Das Paket betrifft Dokumentation und Bildvorlagen. Runtime, Modelle und Spielregeln bleiben Aufgaben ihrer jeweiligen Besitzer.

## Dokumente und Dateien

[Stilguide](../../STILGUIDE.md), [Grafikvertrag](../dev/graphics_reference_revision_contract.md), AGENTS.md, CLAUDE.md, README.md, CODEX_RULES.md, IMPLEMENTATION_STATUS.md, Bildpaket unter docs/art/frontier_20261202.

## Lokale Prüfung und offene Punkte

Verweise, Bilddekodierung, Herkunft mit SHA-256, Git-Diff und Einstiegspfade aus sauberem Checkout prüfen. Bildgenerator-Entwürfe sind keine geprüften Godot-Modelle. Die nächste echte Texturprobe wird am Originalrig im Spiel verglichen.

## Ergebnis der Markdown-Durchsicht

Basis des Inventars: Main efac5fc96. 1.930 versionierte Markdown-Dateien, darunter 1.406 Taskdateien, 138 QA-Dateien und 84 Dateien unter docs/dev. Die Bestandsaufnahme zählt die Dateien und durchsucht sie nach konkurrierenden Stilvorgaben. Inhaltlich geprüft wurden die Einstiegsdokumente, Projektregeln und relevanten Treffer. Eine fachliche Einzelrevision aller historischen Tasks steht aus.

| Fund | Entscheidung |
|---|---|
| Der Guide lag außerhalb von Git. Die README verwies auf eine frühere Galerie und Claude hatte keinen Einstieg im Projektstamm. | Ein Guide im Stamm, Links aus README, AGENTS, CLAUDE, CODEX_RULES, Promptvorlage und Grafikvertrag. Bilder und Quellen liegen im Repository. |
| DESIGN_NOTES beschreibt Kenney und geringe Grafikpriorität sowie Echtzeit ohne Pause. | Historischen Prototypstatus über dem Original vermerkt. Aktuelle Quellen verlinkt. |
| Das damalige Wimmelbildziel im Grafikvertrag kann bei einer Volltextsuche wie eine aktuelle Vorgabe aussehen. | Den Geltungsbereich direkt im Vertrag auf das historische Paket begrenzt. |
| CODEX_RULES nannte nur den Hauptpfad, obwohl AGENTS Taskbranches verlangt und das Projekt Git-Worktrees verwendet. | Zugehörige Git-Worktrees ausdrücklich zugelassen. |
| DECISIONS führte die Heimatbasis noch als menügetrieben. | Kurzfassung an den aktuellen Projektbrief angeglichen. Der begehbare Einstieg und die verfügbaren Basisaktionen bleiben nachvollziehbar. |
| ROADMAP verweist bereits auf TASK_ROADMAP, und GDD_STATUS kennzeichnet das alte DOCX als Inspirationsquelle. | Diese bestehenden Wegweiser beibehalten. Die technische Kenney-Dokumentation zu Sprite-Offsets und Editor-Mapping gilt weiter für die dort bezeichneten Assets. |

Die Zahl der Bilddateien und ihre Prüfsummen stehen im [portablen Bildmanifest](../art/frontier_20261202/bildquellen.json). Kriterien für eine echte Freigabe sind eine gelungene Textur auf der bestehenden Geometrie, Vergleich in Godot bei gleichem Licht und eine Beurteilung im Spielzoom.

## Ergänzung · Pumpstation und Weltmaßstab

Das aktuelle Geländebild im [gemeinsamen Stilguide](../../STILGUIDE.md) verbindet Fables lesbare Plateauabbrüche mit den Deckungsgruppen und dem Bewuchs der eigenen Godot-Studie. Die erste Referenz bestimmt die Hangkontur, die zweite die Detailverteilung. Die Sichtprüfung umfasst den Übergang links oberhalb der Werkstatt, die beidseitige Bachfortsetzung und die Steinansammlungen im taktischen Startblick und der weiteren Übersicht. Der Guide verlinkt das lokal nutzbare HTML-Stilblatt, den Kantenlicht-Ausschnitt und den nativen Bildvergleich. [Bildherkunft](../art/pumpstation_stil/bildquellen.json)

Die Kalibrierung der Modelle und Gebäude am festen logischen Raster ist als [eigener Folgeauftrag](HEX_MASSSTAB_3D_WELT_2026_12_02.md) dokumentiert. Die Probe im Grafiklabor belegt den erzielbaren Bildeindruck. Die Abnahme auf den tatsächlichen Spielkarten steht noch aus.

Die erste unabhängige Fable-Stilprobe zeigt, dass drei versetzte Bänke entlang derselben Grundlinie als Linienband lesbar bleiben. Die ergänzte Grundrissprobe in Markdown und HTML führt Felsnase, zurücklaufende Seitenwand, Einschnitt und auslaufende Unterbank als Abnahmekriterien ein. Der nächste Fable-Auftrag fordert eine einzige native Aufnahme bei 31,68 ohne lose Steine und Pflanzen.
