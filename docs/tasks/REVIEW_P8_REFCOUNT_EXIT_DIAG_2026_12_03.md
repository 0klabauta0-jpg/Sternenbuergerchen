# Einzelner RefCounted-Rest beim Kulissen-Preload

## Ziel und Abgrenzung
Nach Behebung des Tile-/Coroutine-Lecks (`196c437ab`) meldeten ein Anflug- und ein Preload-Lauf jeweils eine einzelne Instanz `RefCounted`, Referenzzaehler 0, ohne Ressourcenrest. Die Meldung wird weder unterdrueckt noch als behoben erklaert.

## Befunde 03.12.2026
Auf Teststand `196c437ab`, Godot 4.6.2, Headless, eigene Wegwerfprofile, `--verbose`, keine Performancebewertung:
- Original `review_p2_resource_preload_verifier`: sechs Laeufe jeweils 5/0, davon ein Lauf mit einer RefCounted-Instanz mit Zaehler 0 und ohne benanntes Script oder Resource-Rest (`%TEMP%/sb_p8_refcount_repeat_1.log` bis `_6.log`).
- Minimaler SceneTree/Autoload-Start ohne Kulissen: acht Laeufe ohne Objekt-/Ressourcenrest (`%TEMP%/sb_p8_empty_1.log` bis `_8.log`).
- Derselbe Preloadtest ohne den ungenutzten View-Preload: acht Laeufe 5/0, davon zwei mit diesem einzelnen RefCounted-Rest (`%TEMP%/sb_p8_noview_1.log` bis `_8.log`). 30 zusaetzliche Process-Frames vor Exit: acht Laeufe 5/0, davon zwei mit dem Rest (`%TEMP%/sb_p8_wait_1.log` bis `_8.log`). Zusaetzliche Frames sind daher kein belastbarer Fix.
- Neutraler serieller Godot-ResourceLoader-Test mit denselben sieben GLBs, ohne Kulissenbesitzer: acht Laeufe, je sieben erfolgreiche Ladevorgaenge, kein Objekt-/Ressourcenrest (`%TEMP%/sb_p8_neutral_1.log` bis `_8.log`). Diese kleine Stichprobe beweist keine Fehlerfreiheit des Ladepfads.
- Eine erste technische Ausfuehrung des gesicherten leeren Probeskripts hatte einen Einrueckungsparserfehler und ist ungueltig; nach Korrektur startet und endet es korrekt (`%TEMP%/sb_p8_finalprobe_empty_fixed.log`). Die drei anderen gesicherten Probeskripte wurden jeweils erfolgreich gestartet; vorhandene 5/0-/Lade-Nachweise sind `%TEMP%/sb_p8_finalprobe_{preload,preload_wait,neutral_loader}.log`.

## Schlussfolgerung und naechster Schritt
Die Beobachtung haengt in dieser kleinen Stichprobe am Preload-/Shutdown-Szenario und ist sporadisch. `--verbose` nennt fuer das Objekt keine konkrete Klasse jenseits RefCounted, keinen Scriptpfad und keinen Besitzer. Weder ein Projektzyklus noch ein Enginefehler ist bewiesen. Fuer einen ursachenbasierten Fix die Instanz in einem Godot-Debugbuild mit Instrumentierung von ObjectDB-Erzeugung und -Freigabe auf ihre Allokationsstelle sowie Thread und Lebensdauer zurueckfuehren; dabei denselben Preload und neutralen Loader als Kontrollen wiederholen. Native Renderpfade separat untersuchen. Nicht einfach Schlafzeiten, `clear()` oder Filter als Korrektur ausgeben.

## Dateien und lokale Pruefung
Diagnosetreiber `scripts/tests/review_p8_refcount_{empty,preload,preload_wait,neutral_loader}_probe.gd`, ausschliesslich isolierte `user://`-Profile; keine Produktions- oder Spielstandsaenderung.
