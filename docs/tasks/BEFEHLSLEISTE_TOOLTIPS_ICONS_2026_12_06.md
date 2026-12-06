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

**Prüfung.** `scripts/tests/befehlsleiste_tooltip_verifier.gd`; Nachbarn `ui_mission_r2_verifier`, `ui_native_r3_mission_readout_verifier`. Bildbeleg: `scripts/tests/befehlsleiste_bild_probe.gd` (Vorher/Nachher im Notizordner).

## Teil 2 · Knöpfe statt Auswahl

Feuerregel als Knopfreihe statt `OptionButton`. Die vier vorhandenen Originalknöpfe (`FireRule*Button`, Callback `_on_fire_rule_button_pressed`) werden sichtbar angeordnet; die aktive Regel kommt aus dem bestätigten Zustand (`state.fire_rule`). Haltungen bleiben die vorhandenen drei Knöpfe, gleich hoch und gleich gestaltet. Keine eigene UI-Wahrheit.

## Teil 3 · Icon-Satz

Folgt nach Abstimmung von Weg und Credits mit dem Dirigenten.

## Risiken / offen

- Unterdrücken wirkt wie Feuer frei; Ordnen ordnet nichts; Flanke läuft keinen Bogen. Gemeldet, nicht still geändert.
- Aufsitzen bricht nach 180 s ab, wenn der Trupp weit weg ist.
