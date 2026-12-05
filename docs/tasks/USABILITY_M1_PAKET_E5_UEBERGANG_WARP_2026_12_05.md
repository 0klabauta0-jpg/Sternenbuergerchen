# Paket E5: Übergang „Schiff geht in den Warp“ (05.12.2026)

## Ziel / Problem
Der Nutzer wünscht Übergangs- und Ladebilder im Stil des Hauptmenübilds. Erstes Motiv: Ein Schiff geht in den Warp, am Ende blitzt der helle Warppunkt auf. Die Hintergrundebene hat eine leichte Parallaxe. Aktueller Stand nach drei Nutzerrunden: Vorn zieht eine kleine, undefinierbare Schiffssilhouette seitlich und weit entfernt vorbei. Grundlage ist die Ideenliste E5 in [USABILITY_M1_PAKET_E_2026_12_05.md](USABILITY_M1_PAKET_E_2026_12_05.md).

## Umfang
- Gemalte Hintergrundebene unter `Assets/curated/uebergang_warp_20261205/`, Herkunft und Prüfsumme in der dortigen README. Die Silhouette zeichnet Godot selbst; dafür gibt es kein Bild-Asset.
- Wiederverwendbare Komponente `scenes/ui/transition_warp.tscn` mit `scripts/ui/transition_warp.gd` (`class_name TransitionWarp`).
- Prüfer `scripts/tests/transition_warp_e5_verifier.gd`.

## Nicht-Ziele
- Kein Einbau in den Ladebildschirm, `homebase_screen.gd` oder `SceneLoadingService`, weil diese Dateien zu D6 gehören. Kein Einbau in die Sternkarte. Die Einbaustellen sind unten nur benannt.
- Keine weiteren Motive. Bisher wurde kein Tripo-Auftrag gestartet.

## Verhalten (Contract der Komponente)
- Die Komponente zeigt nur und verändert weder Spielzustand noch Szenen. Der Aufrufer verbindet `finished(skipped: bool)` vor `play()`.
- Die Dauer ist auf `duration` einstellbar, Standard 2,0 s. Der Wert wird auf 1,5–2,5 s begrenzt. Eine einzige Tween-Spur treibt `progress` von 0 bis 1. Die Komponente verwendet kein `_process`.
- Bei Parallaxe driftet der Hintergrund um etwa 2 % der Bildbreite und zoomt leicht.
- **Gleiten (0–30 %):** Die Silhouette ist etwa 6 % der Bildbreite lang, flach in Graphit und hat eine warme Lichtkante. Sie zieht seitlich von links heran, das Düsenglühen ist ruhig und flackert leicht.
- **Beschleunigen (30–62 %):** Das Tempo steigt, das Glühen wird heller, der Abgasschweif länger und der Rumpf streckt sich leicht (`ship_stretch`).
- **Warp-Eintritt (ab 62 %):** Warplinien in Knochenweiß und vereinzelt Cyan ziehen von vorn am Schiff vorbei nach hinten und laufen dabei zur Schiffslinie zusammen (`warplet_strength`). Das Schiff streckt sich stark und schießt in den Warppunkt; bei 86 % ist es verschwunden.
- Bei 90 % blitzt der Warppunkt auf. Danach blendet ein knochenweißer Vollbildblitz aus. Mit `fade_out_at_end = false` endet der Übergang auf dem Blitz, damit der Aufrufer darunter wechseln kann.
- Klick oder Esc beziehungsweise `ui_cancel` überspringen den Übergang und melden `finished(true)`. Das Ereignis wird in `_input` verbraucht, damit das Spielmenü nicht aufgeht.
- Bei „Bewegungen reduzieren“ (`UiMotion.is_reduced()`) entfällt der Übergang. `play()` meldet sofort `finished(true)`.
- `PROCESS_MODE_ALWAYS` und `TWEEN_PAUSE_PROCESS` lassen den Übergang auch bei angehaltener Welt zu Ende laufen. Mit `free_on_finish` entfernt er sich nach dem Ende selbst; das ist der Standard.

## Einbaustellen (Zuordnung durch den Dirigenten)
1. **Abheben an der Basis → Sternkarte:** `scripts/meta/meta_layer_flow.gd`, `_show_star_map_after_liftoff`. Den Übergang mit `fade_out_at_end = false` über die Ansicht legen und `_show_star_map()` bei `finished` aufrufen. Danach den Übergang ausblenden.
2. **Ende des Ladebildschirms:** `scripts/ui/scene_loading_service.gd` beziehungsweise der Ladebildschirm von D6. Den Blitz auslösen, wenn das Laden fertig ist, zum Beispiel ab `progress = 0.8` bis 1. Dafür ist eine kleine Erweiterung nötig, etwa `play_from(0.8)`. Diese Erweiterung ist nicht gebaut.
3. **Quantensprung auf der Sternkarte:** UI-Seite des Sprungs. Der Zustand bleibt in `scripts/core/singleplayer_space_travel_state.gd` (`_start_quantum`), der Übergang zeigt nur.

## Akzeptanz
- Die Szene lädt. Die Hintergrundebene ist gesetzt, und die Dauer liegt im Rahmen.
- Das Schiff bewegt sich deutlich stärker als der Hintergrund.
- Die Silhouette ist klein. Sie beschleunigt, streckt sich und hat heller werdende Triebwerke. Warplinien erscheinen erst ab dem Eintritt.
- Der Blitz erscheint am Höhepunkt und nicht zu Beginn.
- Klick und Esc überspringen den Übergang. Bei reduzierter Bewegung endet er sofort.
- Ein Volllauf endet selbst mit `finished(false)` und blendet aus.

## Nachbesserung nach Nutzerrückmeldung (05.12.2026)
Rückmeldung zum ersten Bild:
1. Das Schiff stand zu schräg zur Perspektive des Hintergrunds.
2. Die Triebwerke taten nichts.
3. Entscheidung: Das 3D-Modell bleibt, darüber kommt ein Mal-Filter, damit Schiff und Hintergrund wie ein Bild wirken.

Umsetzung:
- **Winkel:** Die Kamera schaut jetzt gerade von hinten mit etwa 13° Erhöhung. Das Schiff startet unter dem Warppunkt und fliegt in Fluchtrichtung hinein; vorher lief es diagonal.
- **Triebwerke:** neuer Knoten `Engines` mit additiv leuchtendem Halo und Kern auf allen vier Düsen. Die Positionen stammen aus `configure_cutlass_ref03` und sind ins Bild projiziert. Die Farben kommen aus `ENTERMESSER_ABGASSTRAHL_2026_12_02`. Im Flug flackert das Glühen, ab 62 % flammt es bis zum Eintauchen auf (`engine_intensity`).
- **Mal-Filter:** Kuwahara, Farbstufen in der Stilguide-Palette, Lichtverlauf, Pinselstruktur und weiche Kanten auf dem Schiff. Der Hintergrund erhält ebenfalls Kuwahara. Es bleibt eine Annäherung durch Bildfilter; Einzelheiten in der Asset-README.
- Hinweis: Eine frühere Meldung schlug vor, die Bilder direkt mit Tripos Bildwerkzeugen zu erzeugen. Die spätere Nutzerentscheidung, beim 3D-Modell mit Mal-Filter zu bleiben, hat das ersetzt. Tripo: weiterhin 0 Credits.

## Zweite Nachbesserung: Silhouette statt Entermesser (05.12.2026)
Neue Nutzeridee, ersetzt die Entermesser-Darstellung der ersten Nachbesserung: eine kleine, undefinierbare Silhouette, seitlich und weit entfernt. Sie beschleunigt, das Triebwerksglühen wird heller, sie streckt sich leicht. Dann folgen der Warp-Eintritt mit Warplinien, die sich zum Schiff ziehen, und am Ende der Blitz. Der gemalte Hintergrund trägt das Bild.
- Silhouette, Glühen und Warplinien zeichnet Godot selbst (`_draw_ship`, `_draw_engines`, `_draw_warplets`). Glühen und Linien sind additiv.
- Der Abgasschweif besteht aus dicht überlappenden Scheinen und bildet so einen durchgehenden Strahl. Einzelne „Blasen“ waren beim Einsatz-Abgasstrahl bemängelt worden.
- Das Entermesser-Bild und die Düsendaten sind entfernt, ebenso das Blender-Renderskript. Der Hintergrund-Erzeuger malt nur noch den Hintergrund und erzeugt ihn byte für byte gleich.

## Lokale Prüfung
Die Prüfung lief in einer eigenen kleinen Prüfkopie mit eigenem Import-Cache. Die Kopie enthält nur die neue Szene, ihr Skript, `UiMotion`, `UiTokens`, das Hintergrundbild und den Prüfer. Der gemeinsame Import-Cache des Worktrees ist eine Junction und darf nur gelesen werden. Deshalb enthält er die neuen Bilder noch nicht.
- `transition_warp_e5_verifier` headless: 31/0, Exit 0, ohne `ERROR` oder `SCRIPT ERROR`. Laufzeit unter 10 s. Neu geprüft werden die Größe der Silhouette, Flackern, das Hellerwerden der Triebwerke, Streckung, Beschleunigung und der Beginn der Warplinien.
- Mit Bildern ohne `--headless` (Vulkan, 1920 × 1080): 36/0.
- Standbilder unter [docs/qa/usability_m1_paket_e5_20261205/](../qa/usability_m1_paket_e5_20261205/): `transition_warp_anfang`, `_beschleunigen`, `_warp_eintritt`, `_aufblitzen`, `_blitz` (JPG). Ich habe die Bilder angesehen:
- **Anfang:** Die kleine dunkle Silhouette steht links mit schwachem blauem Glühen.
- **Beschleunigen:** Die Silhouette ist näher am Punkt, das Glühen heller und ein Schweif setzt ein.
- **Warp-Eintritt:** Ein gestreckter Rumpf, ein durchgehender blauer Strahl und waagerechte Warplinien um die Schiffslinie.
- **Aufblitzen:** Die Linien laufen zum hellen Warppunkt zusammen.
- **Blitz:** Am Höhepunkt eine knochenweiße Fläche.
- Die `.import`-Datei des Hintergrunds stammt aus dem Import der Prüfkopie. Der Pfad stimmt mit dem Projektpfad überein, deshalb gilt sie auch im Hauptprojekt.

## Grafikstand (Vertrag `graphics_reference_revision_contract.md`)
- Referenz: Hauptmenübild „Rampe mit Trupp, Mond und Außenposten“.
- Ist-Stand: Kandidat mit nativer Godot-Aufnahme. Nicht integriert, Nutzerurteil offen.
- Abstand: Der Nebel ist weicher als die deckenden Pinselstriche der Referenz. Die flache Silhouette umgeht die Frage nach dem Malstil des Schiffs. Vorschlag in der Asset-README.
- Tripo: 0 Credits verbraucht.

## Risiken / offen
- Das Esc-Verbrauchen setzt voraus, dass der Übergang im Baum nach dem Autoload `GlobalEscapeMenu` liegt. Das gilt für die aktuelle Szene und für Kinder davon. Ein Einbau in einen Autoload-CanvasLayer muss das erneut prüfen.
- Im Spiel ist der Übergang noch nicht zu sehen, bis eine Einbaustelle ihn aufruft.
