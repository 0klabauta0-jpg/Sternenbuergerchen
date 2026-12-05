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

## Einbau (05.12.2026, Folgeauftrag des Dirigenten)
Der Übergang ist jetzt an zwei Stellen eingebaut. Er bleibt reine Anzeige und berührt keinen Spielzustand.

### Ziel und Zustandsbesitz
- Nutzerwunsch: Am Ende des Ladens blitzt der helle Warppunkt auf. Nach dem Abheben an der Basis geht das Schiff in den Warp, danach kommt die Sternkarte.
- Der Zustandsbesitz bleibt unverändert. Der Ladedienst besitzt weiter den Ladevorgang, `meta_layer_flow` die Ansicht, die Laufzeit den Flug. Der Übergang wird nur angezeigt und danach entfernt.

### Umfang
- `scripts/ui/transition_warp.gd`: neu ist `play_from(start_progress)`. Die Restdauer ist der passende Anteil von `duration`; `play()` ruft `play_from(0.0)` auf.
- **Ende des Ladebildschirms** (`scripts/ui/scene_loading_service.gd`):
  - `change_scene` stößt das Laden der Übergangsszene im Hintergrund an (`load_threaded_request`).
  - Wenn die Nachlaufphase endet und der Ladebildschirm sichtbar war, ruft der Dienst erst `_finish` auf und meldet `loading_finished`. Erst danach legt er den Übergang auf einer eigenen CanvasLayer (201) über die neue Szene und startet `play_from(0.8)`. Der Lauf dauert 0,4 s: Warplinien, Blitz, Ausblenden.
  - Ist die Übergangsszene noch nicht fertig geladen, entfällt der Blitz. Es gibt kein Warten und kein Laden auf dem Hauptfaden.
  - Bei reduzierter Bewegung entfällt er ebenfalls.
  - Für Prüfer gibt es `is_finish_warp_active()` und `get_finish_warp()`.
- **Abheben → Sternkarte** (`scripts/meta/meta_layer_flow.gd`, `_show_star_map_after_liftoff`):
  - Während des Abhebens (bis 2,5 s) lädt die Übergangsszene im Hintergrund.
  - Danach läuft der Warp mit 1,8 s und `fade_out_at_end = false` auf CanvasLayer 120. Bei `finished` erscheint die Sternkarte unter dem Blitz, der dann in 0,3 s ausblendet.
  - Überspringen zeigt die Sternkarte sofort.
  - Wechselt die Ansicht oder beginnt ein neuer Abflug, entfällt der verspätete Wechsel wie bisher (Seriennummer). Ein laufender Übergang wird dabei entfernt.
  - Bei reduzierter Bewegung kommt die Sternkarte wie bisher sofort.
  - Für Prüfer gibt es `is_liftoff_warp_active()` und `get_liftoff_warp()`.

### Nicht-Ziele
- Kein Einbau beim Quantensprung auf der Sternkarte (Einbaustelle 3). `star_map_canvas.gd` gehört der Warp-Sternkarten-Sitzung.
- Keine Änderung an Hauptmenü, Karten oder Generator.

### Akzeptanz
- Der Blitz kommt erst, wenn die Zielszene steht, nie während `is_loading()`. Das Laden wird nicht länger: `loading_finished` kommt im selben Bild wie vorher.
- Der Übergang endet nach höchstens 2,5 s, lässt sich mit Klick oder Esc überspringen und entfällt bei reduzierter Bewegung.
- Nach dem Abheben folgt der Warp und darunter die Sternkarte. Danach ist der Übergang entfernt.

### Prüfung
- Neuer Prüfer `scripts/tests/transition_warp_e5_einbau_verifier.gd` (headless, unter 5 s) prüft den Ladebildschirm in vier Fällen:
  - kalt: ohne Blitz, ohne Wartezeit
  - warm: Blitz im Bild von `loading_finished`, Verlauf ab 0,8, Blitz erreicht, Ende nach 0,4 s
  - Klick überspringt
  - reduzierte Bewegung: ohne Blitz

  Mit `-- --shots=<ordner>` und ohne `--headless` entstehen Bildbelege.
- `boarding_liftoff_d12_verifier` ist erweitert:
  - Der Warp beginnt nach dem Abheben (höchstens 2,5 s).
  - Die Sternkarte erscheint erst danach unter dem Blitz und höchstens 2,5 s nach Warpbeginn.
  - Danach ist der Übergang entfernt.
  - Im Ableger mit reduzierter Bewegung gibt es keinen Übergang.
- Die alte Zeitgrenze „Sternkarte ≤ 2,6 s nach Start“ ist ersetzt. Sie gilt jetzt für den Warpbeginn, weil der Übergang dazwischenliegt.

### Risiken / offen
- Esc verbraucht der Ladeende-Blitz nur, wenn die neue Szene Esc nicht schon vorher in `_input` behandelt; die aktuelle Szene liegt im Baum hinter den Autoloads. Der Blitz dauert nur 0,4 s und deckt die Szene nicht dauerhaft ab.
- Beim Abheben kommt die Sternkarte jetzt rund 1,8 s später als vorher (Abheben + Warp). Mit Klick oder Esc lässt sich das abkürzen. Nutzerurteil offen.

### Ergebnisse (05.12.2026)
Alle Läufe headless, jeweils mit Exit 0 und ohne `SCRIPT ERROR`.

| Prüfer | Ergebnis | Hinweis |
|---|---|---|
| `transition_warp_e5_einbau_verifier` | 17/0 | 2 s |
| `transition_warp_e5_verifier` | 31/0 | |
| `scene_loading_service_20261127_verifier` | 25/0 | Die 2 `ERROR`-Zeilen stammen vom gewollten Test mit falschem Pfad. |
| `scene_loading_busy_20261128_verifier` | 26/0 | Mit leerem Profil (eigenes APPDATA). Mit dem echten Profil schlägt Fall 4 fehl, weil dort ein Spielstand liegt und Fortsetzen gelingt. Das ist kein Befund. |
| `skirmish_prepared_starts_test` | 209/0 | |
| `campaign_menu_start_test` | 43/0 | |
| `boarding_liftoff_d12_verifier` | 53/0 | Warp ab 2283 ms, Sternkarte 2005 ms danach unter Blitz-Deckung 1,00. |
| `boarding_liftoff_d12_reduced_verifier` | 36/0 | |
| `leistung_d6_hb4_20261205_verifier` | 16/0 | Eigenes APPDATA. `load_map` 0,0 ms, `_ready` 16,5 s (Budget 26 s). |

Bildbelege ohne `--headless` (Vulkan, 1920 × 1080) liegen unter [docs/qa/usability_m1_paket_e5_einbau_20261205/](../qa/usability_m1_paket_e5_einbau_20261205/). Ich habe die Bilder angesehen:
- `ladeende_0_ladebildschirm`: Der Ladebildschirm steht bei 90 % mit „Spielwelt wird aufgebaut“.
- `ladeende_1_warplinien`: Warplinien in Knochenweiß und Cyan, die gestreckte Silhouette vor dem hellen Warppunkt.
- `ladeende_2_blitz`: Eine knochenweiße Fläche, die Linien sind nur noch schwach zu sehen.
- `ladeende_3_ausblenden`: Der Übergang wird durchsichtig, darunter ist die Zielszene mit ihrer Beschriftung zu erkennen.
- `ladeende_4_zielszene`: Nur noch die Zielszene ist zu sehen.

Das Abheben an der Basis ist nur strukturell geprüft (D12). Ein Bild aus einer echten Kampagne fehlt, weil kein langer Kampagnenlauf gewünscht ist. Die Einzelbilder des Bauteils zeigen dieselbe Szene; sie liegen unter `docs/qa/usability_m1_paket_e5_20261205/`.

Nebenbefund außerhalb des Auftrags: Der Ladetipp im Bild ist ein englischer Katalogtext („Confirm, Override, …“). Er stammt aus `data/contextual_help_catalog.json` und ist nicht Teil von E5.

Prüfumgebung:
- Der gemeinsame Import-Cache enthält `warp_hintergrund.png` noch nicht. Deshalb ist `.godot/imported` hier ein Hardlink-Spiegel des Caches aus `basis-karte-rechteck` und nicht nur eine Junction.
- Die `.ctex` des Hintergrunds habe ich in einer kleinen eigenen Prüfkopie mit eigenem Cache erzeugt und in den Spiegel kopiert. Der gemeinsame Cache bleibt unverändert.
- Ungetrackte `.import`-Begleitdateien und ausgepackte Modelltexturen sind ebenfalls lesend verlinkt beziehungsweise kopiert. Nichts davon ist eingecheckt.
