# Befehlsleiste im Einsatz: Tooltips, Knopfreihen, Icon-Satz (06.12.2026)

Playtest-Wunsch des Nutzers. Drei Teile, je ein Commit.

## Teil 1 · Tooltips ordnen und erklären

**Problem.** Die Hover-Hilfe der Befehlsknöpfe lautet zum Beispiel „Ziel | Bewegen“. „Ziel“ ist der Name der Befehlsgruppe aus `MissionCommandHierarchyContract.get_group_labels()`, kein Teil des Befehls. Der Nutzer weiß nicht, was „Ziel“, „Leeren“, „Löschen“ und „Ordnen“ tun.

**Ursache.** `_build_command_hierarchy_tooltip` (Controller) setzt `Gruppe | Name | Hinweis | Sperrgrund` in eine Zeile. Mehrere Hinweise beschreiben ein Verhalten, das der Code nicht hat („Plan ordnen“, „Angriffsbereich auswählen“).

**Was die Befehle laut Code tun** (geprüft am 06.12.2026, `scripts/tests/mission_tactical_sandbox_controller.gd` = C):
- Bewegen (1): läuft zum gewählten Feld; ohne weiteren Wegpunkt folgt automatisch Rundumverteidigung „DEF 360“ (C `_apply_default_fireteam_behavior`).
- Halten (2): Verteidigungsstellung am gewählten Feld. Kein Kreismodus. Gebiet halten geht als Rechteck: rechte Maustaste gedrückt ziehen.
- Flanke (3): kein Bogen. Die Wegsuche gewichtet Gefährdung stärker (Flanke-Kosten in `simulation_root.gd`); nur bei schwacher Befehlstreue wird der Zielpunkt seitlich versetzt.
- Nehmen (4): greift das Feld an und besetzt es; genommen, wenn im Umkreis 2 s kein Gegner ist.
- GO (G): führt die Pläne der gewählten Trupps aus (Wegpunkt, dann Gebietsbefehl). Der Planmodus-Schalter am GO-Knopf bestimmt, ob Rechtsklick nur plant oder sofort ausführt.
- Ziel: Zielmarke setzen. Knopf, dann Feld anklicken; das Feld wird gewählt und die Befehle 1–4 laufen dorthin. Kein Angriffsbefehl.
- Leeren: setzt die Zielmarke zurück auf das Einsatzziel. Löscht keinen Befehl.
- Löschen (Entf): löscht den angewählten Wegpunkt oder Gebietsbefehl.
- Ordnen (T): zentriert nur die Kamera auf den gewählten Trupp.
- Feuerregeln: halten = schießt nie von selbst; Antwortfeuer = nur nach Beschuss; frei = sichtbare Gegner; Unterdrücken = derzeit wie frei, eigene Niederhaltewirkung fehlt.
- Haltungen: Tempo, Deckungsvorrang, Sicht und Vorgehen beim Nehmen (paarweise / Sprünge / Sturmlinie).
- Aufsitzen: Trupp läuft aus jeder Entfernung zum Schiffszugang; einsteigen erst, wenn alle innerhalb von 128 Welteinheiten (rund zwei Felder) stehen. Nach 180 s ohne Ankunft bricht das Aufsitzen ab.

**Änderung.** Der Vertrag `MissionCommandHierarchyContract` hält je Aktion Spielername, Taste und Erklärung. Der Tooltip lautet: erste Zeile Name und Taste, darunter die Erklärung, ggf. „Gerade nicht möglich: …“. Gruppenpräfix entfällt. Haltungen, Feuerregel-Auswahl und Aufsitzen lesen dieselben Texte. Haltung „Offensiv“ heißt jetzt „Aggressiv“.

**Zustandsbesitz.** Unverändert. Nur Anzeigetexte; Befehlswege und Gameplay bleiben, wie sie sind.

**Nicht-Ziele.** Verhalten von Ordnen, Unterdrücken, Flanke oder Aufsitzen ändern. Abweichungen gehen als Befund an den Dirigenten.

**Akzeptanz.**
- Kein Befehlstooltip enthält mehr „Ziel | “ oder ein anderes Gruppenpräfix.
- Erste Zeile = Spielername (+ Taste, falls belegt); zweite Zeile = Erklärung.
- Ziel, Leeren, Löschen, Ordnen und Aufsitzen beschreiben das Verhalten aus dem Code.

**Nachtrag Bildrand.** Zeilen über 64 Zeichen brechen um (`wrap_tooltip_line`). Akzeptanz: Kein Tooltip ist breiter als nötig; das Fenster von Aufsitzen, Unterdrücken und GO liegt bei 1920×1080 und 1280×720 ganz im Bild. Godot hängt das Tooltip-Fenster intern an den Knopf; headless setzt es nicht in den Bildschirm, deshalb prüft nur der gerenderte Lauf die Position.

**Prüfung.** `scripts/tests/befehlsleiste_tooltip_verifier.gd` (headless und gerendert mit `--resolution`); Nachbarn `ui_mission_r2_verifier`, `ui_native_r3_mission_readout_verifier`. Bildbeleg: `scripts/tests/befehlsleiste_bild_probe.gd` (Vorher/Nachher im Notizordner).

## Teil 2 · Knöpfe statt Auswahl

**Problem.** Die Feuerregel war eine Auswahlliste (`A5FireRuleSelector`), die Haltung drei Knöpfe in einem eigenen Rahmen. Beide sahen verschieden aus; die aktive Feuerregel sah man nur als Text in der Liste.

**Änderung.** Zwei gleich gebaute Zeilen im Truppfeld: Kopfwort „Haltung“ bzw. „Feuer“, rechts die Knöpfe auf derselben Breite, 28 px hoch, gleiche Schrift, aktive Wahl mit Auswahlrahmen (`THEME.style_command_button(…, "selected")`).
- Feuer: Die vier vorhandenen Originalknöpfe `FireRule*Button` sind selbst die Reihe (Callback `_on_fire_rule_button_pressed` → `set_selected_fireteams_fire_rule`). Hervorgehoben ist `state.fire_rule`, also der bestätigte Wert.
- Haltung: Die drei vorhandenen Knöpfe ohne Rahmen; gewählt ist, was der Controller als bestätigte Haltung setzt (`button_pressed`).
- Die Auswahlliste bleibt als unsichtbarer Kompatibilitätsknoten. Der Controller nimmt ihre Sichtbarkeit nur noch, solange sie sichtbar ist; sonst gilt die Sichtbarkeit der Knöpfe selbst (sonst stünde „Hier nicht verfügbar“ im Tooltip).
- Beim friedlichen Stationsbesuch bleiben die Feuerknöpfe wie bisher die Liste ausgeblendet.

**Zustandsbesitz.** Unverändert. Die UI liest `state.fire_rule` und `button_pressed`; Klicks laufen über die bisherigen Befehlswege.

**Akzeptanz.** Vier Feuer- und drei Haltungsknöpfe sichtbar, gleich hoch, bündig; genau ein Knopf je Reihe hervorgehoben; nach Klick wandert die Hervorhebung erst über den bestätigten Zustand; keine Auswahlliste sichtbar; bedienbarer Feuerknopf ohne Sperrgrund im Tooltip.

**Prüfung.** `scripts/tests/befehlsleiste_knopfreihen_verifier.gd` (1920×1080 und 1280×720). Bildbeleg `teil2_vergleich.png` im Notizordner.

## Teil 3 · Icon-Satz

**Entscheidung des Nutzers (06.12.2026): „Silhouette“.** Grundlage ist die Probe mit 4 Icons in je 3 Varianten, 220 Credits (Bögen im Notizordner des Dirigenten, `befehlsleiste_icons/probe/`). Frei stehende Silhouetten bleiben bis 20 px lesbar. In eine Platte geprägte Motive werden zum Klotz. Tripo-Texturen wählen ihre Farben selbst und passen nicht zusammen.

**Weg.**
- Tripo `text_to_model` HD v3.1 ohne Textur, Flächenlimit 20 000, Prompt-Rahmen „frei stehende Silhouette, keine Platte, kein Sockel“.
- Export als FBX (Preset blender). Die GLB aus `model_url` ist meshopt-komprimiert, das lesen Godot und Blender nicht.
- `tools/icon_satz_rendern_blender.py` rendert alle Icons mit einem Material und einem Licht.
- `tools/icon_satz_bogen.py` setzt die Kontur aus der Alpha-Maske und baut den Vergleichsbogen.
- Die Akzentfarbe je Gruppe setzt der Renderer, nicht Tripo. Die Farben werden mit dem UI-Baukasten abgestimmt (Lämpchenfarben Ocker `f4bf62`, Cyan `7fe9ea`, Grün `8be07a`, Titel `e4d6b9`).
- Ausgabe als PNG 128 px mit `.import` unter `Assets/curated/ui_icons_render/`.

**Form je Einsatzort.** Gerendert für die 64er-Befehlskacheln und die Sternkarte (Leiste 20 px, Marker 18–28 px). Einfarbige SVG im Baukastenstil (24er Raster, Strich ~1,5) für die Knopfreihen (Icon 12 px) und die Anflugknöpfe (30 × 26).

**Abstimmung UI-Baukasten (06.12.2026, bestätigt mit zwei Änderungen).**
- SVG: 24er Raster, runde Enden, ohne Rahmen, weiß + modulate, ID in `UiShellIcons`. Für die 12-px-Knopfreihen Strich **2,0** (sonst 0,75 px, verschwimmt); Anflugknöpfe (~20 px) Strich 1,5. Jede SVG mit `.import` in git.
- Gerendert: Grund Knochenweiß `e4d6b9`, Akzent nur auf einem Modellteil: Ocker `f4bf62` Kampf und Wirtschaft (Angreifen, Ziel, Nehmen, Credits, Handel, Aufträge), Cyan `7fe9ea` Bewegung und Navigation (Bewegen, Flanke, Aufsitzen, Auge, Karte, Reichweite, Erreichbar, Sprit), Grün `8be07a` Leute und Basis (Trupp, Basis, Kommendes), ohne Akzent GO, Halten, Leeren, Löschen, Ordnen. GO liegt im Kit auf der Ockerplatte (`knopf_haupt`), daher dort kein Ocker.
- Die Kachel ist der Grund. Nur dünne Petrol-Kontur, rund 1 px in Endgröße, kein Halo, keine eigene Platte. Gesperrt per modulate `TEXT_DISABLED`, keine eigenen Graufassungen.

**Liste und Credits (Richtwert 15 je Modell ohne Textur).**

| Gruppe | Icons | Form | Modelle |
|---|---|---|---|
| Befehle | Bewegen (neu, frei stehender Pfeil), Halten, Flanke, Nehmen, Angreifen, GO, Ziel, Leeren, Löschen, Ordnen, Aufsitzen | gerendert | 11 |
| Sternkarte | Auge, Karte, Reichweite, Trupp, Basis, Aufträge, Handel, Erreichbar, Credits, Kommendes, Sprit | gerendert | 11 |
| Schiff | Sturmvogel | gerendert, Probe B (Adler) liegt vor | 0 |
| Feuermodi | Halten, Antwort, Frei, Unterdrücken | SVG | 0 |
| Haltungen / Anflug-Haltung | Vorsichtig, Normal, Aggressiv | SVG | 0 |
| Anflugarten | Tief, Normal, Steil | SVG | 0 |

Summe: 22 Modelle × 15 = 330 Credits, dazu eine Reserve von 9 Wiederholungen × 15 = 135 Credits. Gesamt höchstens **465 Credits**. Bewegen ist in der Probe dreimal misslungen, daher die Reserve. Nicht verbrauchte Reserve wird nicht ausgegeben.

**Akzeptanz.** Jedes gerenderte Icon ist bei 20 px als Silhouette erkennbar, gemeinsames Material, Kontur und Licht. Vorher/Nachher-Bild je Einsatzort. Die Icons sind ohne Text, der Name steht im Tooltip. Die Bilder liegen mit `.import` in git.

**Offen.** Freigabe der Credits durch den Nutzer. SVG-Form und Akzentfarben mit dem UI-Baukasten. Einbau in die Anflugknöpfe (`approach_profile_picker.gd`) erst nach Merge der Sitzung Anflugkarte.

### Umsetzung Teil 3 (06.12.2026)

**Credits.** Freigabe des Nutzers „Ja, 465 frei“. Angenommen und gerechnet: 22 Modelle HD ohne Textur, davon 17 Erstversuche und 5 Wiederholungen (Bewegen, Ordnen, Basis, Aufträge, Handel). Das sind 22 × 15 = **330 Credits** (Richtwert). Fünf Aufträge (Aufsitzen, Auge, Karte, Reichweite, Trupp) hängen seit 09:47 in „admitting“ mit `admission_unconfirmed`. Ob Tripo sie berechnet, ist offen, höchstens 75 Credits, im ungünstigsten Fall zusammen also 405. Nicht neu geschickt: Eine Neusendung könnte doppelt zählen und die Kappe von 465 überschreiten. Die FBX-Exporte laufen über das Exportkontingent.

**Geliefert.**
- 18 gerenderte Icons, PNG 128 px mit Kontur, `.import` mit Mipmaps (Verkleinerung bis etwa 3,5-fach) unter `Assets/curated/ui_icons_render/`: bewegen (Stiefel), halten, flanke, nehmen, angreifen, go, ziel, leeren, loeschen, ordnen, erreichbar, auftraege, handel, credits, kommendes, sprit, basis, sturmvogel (Adler aus Probe B). Zugriff über `CommandIconSet` (`scripts/ui/command_icon_set.gd`).
- 10 SVG-Zeichen mit `.import` und Kennungen in `UiShellIcons.PARAMETER_IDS`: feuer_halten/antwort/frei/unterdruecken, haltung_vorsichtig/normal/aggressiv (Strich 2,0), anflug_tief/normal/steil (Strich 1,5).
- Werkzeug: `tools/icon_satz_bogen.py --export` schreibt die Spielfassung.

**Einbau.**
- Befehlskacheln (`mission_a5_hud_layout.gd`): gerendertes Icon ohne Wort, mittig im freien Feld unter der Tastenkappe (bis 56 % der Kante, rund 32 px in der 64er-Kachel). Gesperrt per modulate `TEXT_DISABLED`. Der Name steht im Tooltip (Teil 1) und als Metadatum `a5_player_label`. Fehlt die Datei, bleibt das Strichzeichen mit Wort.
- Knopfreihen Feuer und Haltung: Strichzeichen 16 px ohne Wort. Der Name ist die erste Tooltip-Zeile.
- Sternkarte, Filterchips Aufträge, Handel, Erreichbar: gerendertes Icon 20 px im Zustand Aus. Ein zeigt weiter den Haken (O9: Zustand nicht nur über Farbe).
- Merkmal `release_firefight_command_matrix_readable`: Lesbar heißt jetzt Wort **oder** Icon plus Tooltip.

**Hängende Tripo-Aufträge (Entscheidung Dirigent, 06.12.2026: nicht erneut schicken, nur vermerken).** Status „admitting“, `admission_unconfirmed`, seit 09:47:
- aufsitzen `01a24ac0-253c-7caa-8e54-c1058c9d92e1`
- auge `01a24ac0-2733-71fd-a80b-6365ee7c225a`
- karte `01a24ac0-292f-7693-a981-60ec53cff50d`
- reichweite `01a24ac0-2b39-73e9-a369-9cf67cfa4f6e`
- trupp `01a24ac0-2d28-7ad4-8412-8fd6fc95572a`

Schlüssel `sb-iconsatz-20261206-<name>-1`. Ob Tripo sie berechnet, ist offen, höchstens 75 Credits. Läuft einer doch noch durch, liegt das Modell im Konto bereit (Export als FBX, Preset blender).

**Nachbesserung ohne neue Credits (06.12.2026).** Der Renderer kann lose Teile weglassen (`name=pfad#drop=2`) und Flächen oberhalb einer Höhe in einem Streifen abschneiden (`#cut=zmin,ymin,ymax`).
- Bewegen: Das Cyan-X neben dem Stiefel ist weg (`bewegen_2.fbx#drop=2`).
- Basis: Statt des Marktstands steht jetzt der erste Versuch (Hütte mit Kuppel und Antenne) ohne das Kreuz auf dem Dach (`basis_1.fbx#cut=0.76,-0.12,0.12`). Die Teile des zweiten Versuchs wegzulassen hat nicht getragen: Dabei kippt die dünnste Achse und mit ihr der Blickwinkel.

**Nicht eingebaut (bewusst).**
- Sternkarten-Leiste (Basis, Trupp, Karte, Reichweite, OM-Karte) und Kopfzeile (Credits, Kommendes, Sprit): an den UI-Baukasten übergeben (Notiz `ui_baukasten/UEBERGABE_ICONS_LEISTE_KOPFZEILE.md`). Die Bausteine nutzen Sternkarte und Heimatbasis gemeinsam, und die Leiste färbt ihre Zeichen per modulate.
- Sturmvogel: Das Kartensymbol macht die Sitzung Sternkarte. Das UI-Icon liegt bereit.
- Anflugknöpfe: erst nach dem Merge der Sitzung Anflugkarte, die Zeichen liegen bereit.

**Schwächen nach eigener Sicht (kein Nutzertest).** Löschen (X mit Ecken) ist bei 20 px unruhig. Basis und Bewegen sind nachgebessert (siehe oben).

**Prüfung.** `befehlsleiste_icons_verifier` (neu): Kacheln, Reihen, Bestand, `.import`, Tastenkappe, Sperre. `star_map_o9_verifier` (Chips). `ui_shell_icons_import_verifier` (75 SVGs). Angepasst an die neue Darstellung: `befehlsleiste_tooltip_verifier`, `reference_polish_r3_20261106_native_labels_verifier`. Läufe in einer Prüfkopie mit eigenem Cache für die neuen Bilder (gemeinsamer Cache nur lesend als Hardlinks, die neuen Importe aus der isolierten Importkopie).

## Risiken / offen

- Unterdrücken wirkt wie Feuer frei; Ordnen ordnet nichts; Flanke läuft keinen Bogen. Gemeldet, nicht still geändert.
- Aufsitzen bricht nach 180 s ab, wenn der Trupp weit weg ist.
