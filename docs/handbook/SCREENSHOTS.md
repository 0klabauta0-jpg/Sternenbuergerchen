# Handbuch: Bildliste

Bildstellen in `docs/handbook/handbuch.html`. Ein Bild erscheint dort automatisch, sobald
`docs/handbook/shots/<id>.png` existiert. Fehlt es, zeigt die Seite einen Platzhalter mit Motiv und Weg.

Aufnahmeregeln:
- PNG, moeglichst 1920x1080, Spielfenster ohne Desktop-Rahmen.
- Native Spielaufnahme aus dem aktuellen Stand; keine Nachbearbeitung ausser Zuschnitt.
  Zusammengesetzte Motive (z. B. `ruestung_drei_stufen`, `gelaende_hex_vs_landschaft`) als ein Bild nebeneinander.
- Nach der Aufnahme Status hier auf `vorhanden` setzen und den Codestand (Commit) notieren.
- `shots/` enthaelt eine `.gdignore`, damit Godot die Bilder nicht importiert.

Erzeugt aus dem HTML (48 Bildstellen). Bei neuen Bildstellen im HTML diese Liste mitpflegen.

| ID | Kapitel | Motiv | Weg im Spiel | Status |
|---|---|---|---|---|
| `ueberblick_heimatbasis` | 1 Worum es geht | Heimatbasis mit Gebäuden, zwei Landepads, Personen und linker Leiste | Neue Kampagne starten, Leiste „Basis“ öffnen, Kamera so drehen, dass beide Pads und beide Gebäude sichtbar sind | offen |
| `wachstum_start_gegen_spaet` | 1 Worum es geht | Zwei Basisaufnahmen nebeneinander: Kampagnenstart (2 Personen, 1 Cutlass, 1 Pad) und Gefecht-Start „Spät“ (30 Personen, volle Pads) | Neue Kampagne → Basis aufnehmen; Hauptmenü → Gefecht → Spät → Basis aufnehmen; zusammensetzen | offen |
| `ueberblick_einsatz` | 2 Was das Spiel kann | Laufender Bodeneinsatz: Trupp in Deckung, Weglinie, Befehlsfeld unten, Meldungen oben | Kampagne, Auftrag 1 (Aschental): nach der Landung Trupp wählen und einen Bewegungsbefehl setzen, Aufnahme kurz vor GO | offen |
| `hauptmenue_kampagne_offen` | 3 Hauptmenü und Modi | Hauptmenü mit aufgeklapptem Punkt „Kampagne“ und Fortsetzen-Infozeile (Ort · Datum · Credits) | Mit vorhandenem Basisstand das Spiel starten, „Kampagne“ anklicken | offen |
| `gefecht_karten_truppenwahl` | 3 Hauptmenü und Modi | Gefecht-Untermenü mit Kartenliste und den Starts Früh / Mittel / Spät | Hauptmenü → Gefecht | offen |
| `nebenauftrag_fraktion_ruf` | 4 Kampagne, Aufträge, Ruf | Nebenauftrag im Smart Mobile mit Auftraggeber, Belohnung und Rufwirkung | Nach Auftrag 2 heimkehren → Smart Mobile → „Nachtwache bei Müller“ auswählen | offen |
| `smart_mobile_auftraege` | 4 Kampagne, Aufträge, Ruf | Smart Mobile mit Haupt-, Neben- und Daueraufträgen; „Satellitendaten bergen“ ausgewählt mit Zielen und Belohnung | Heimatbasis → Leiste „Smart Mobile“ → Auftrag 1 auswählen | offen |
| `heimatbasis_begehbar` | 5 Heimatbasis | Basisansicht mit Anja Voss und Pilot zwischen Gebäuden und Pads, eine Person ausgewählt mit Befehlsleiste | Neue Kampagne → Leiste „Basis“ → Person anklicken | offen |
| `basis_bett_automatisch_ruhen` | 5 Heimatbasis | Person liegt im Bett, Schalter „Automatisch ruhen“ sichtbar | Person auswählen, 20 s ohne Auftrag stehen lassen | offen |
| `werkstatt_entwicklung_fertigung` | 5 Heimatbasis | Werkstatt mit Entwicklungsbaum und Fertigungsliste samt Kosten | Heimatbasis → Basis → Werkstatt (am besten nach dem Chip-Auftrag) | offen |
| `datenterminal_chip_hochladen` | 5 Heimatbasis | Datenterminal mit Eintrag „Chip geborgen · zuhause hochladen“ | Nach Auftrag 1 heimkehren und landen → Basis → Datenterminal | offen |
| `charakterblatt_werte` | 6 Personal und Entwicklung | Charakterblatt mit Portrait, Abzeichen, Kernwerten in Worten, XP und FTL Impact | Heimatbasis → Personal → Doppelklick auf eine Personenkarte | offen |
| `polisa_anwerbung` | 6 Personal und Entwicklung | Polisa-Anwerber mit vier Angeboten: Rolle, Erfahrung, Preis | Zur Polisa fliegen, anlegen → Anwerbung | offen |
| `ausruestung_slots_lager` | 7 Ausrüstung und Waffen | Personenausrüstung mit Rüstung, Primär, Sekundär, Rucksack und daneben das Basislager mit Mengen | Heimatbasis → Trupp → Person wählen | offen |
| `ruestung_drei_stufen` | 7 Ausrüstung und Waffen | Dieselbe Figur in leichter, mittlerer und schwerer Rüstung nebeneinander | Eine Person dreimal umrüsten und jeweils in der Basis aufnehmen, danach zusammensetzen | offen |
| `flugdeck_plaetze` | 8 Schiffe und Flugdeck | Flugdeck: Cutlass-Umriss mit Pilot, Turmschütze und 2×3 Passagieren, drei Bereitschaftslampen, Knopf „Abheben“ | Heimatbasis → Flugdeck, Trupp auf die Cutlass ziehen | offen |
| `flugdeck_abheben_gesperrt` | 8 Schiffe und Flugdeck | Gesperrter Abheben-Knopf mit Grund (z. B. kein Pilot), rote Lampe | Flugdeck ohne zugewiesenen Piloten öffnen | offen |
| `sternkarte_treibstoff_reichweite` | 9 Sternkarte und Reise | Sternkarte Börner mit Ortsbaum, OM-Knöpfen und eingeschaltetem „Treibstoff & Reichweite“ | Nach dem Abheben Leiste „Sternkarte“ öffnen, Schalter einschalten | offen |
| `quantum_sprung_fortschritt` | 9 Sternkarte und Reise | Anzeige „Warp-Sprung → Ziel · NN %“ mit Knopf „Sprung abbrechen“ | Im Mondorbit den Ziel-Planetenorbit anklicken und springen | offen |
| `anflug_starten_ort` | 9 Sternkarte und Reise | Orbit von Neralis, Zielort Aschental gewählt, Knopf „Anflug starten“ | Nach dem Sprung im Orbit von Neralis Aschental anklicken | offen |
| `kestrel_frachtaufzug` | 10 Geld, Handel, Fracht | Handelsposten Kestrel: Versorgung mit gewähltem Schiff, Frachtaufzug und Knöpfen „Frachtaufzug → Schiff“ / „Schiff → Frachtaufzug“ | Nach Kestrel fliegen, beim Händler anmelden, Schiff auf Servicepad, Versorgung öffnen | offen |
| `schiffskarte_anflugstil` | 11 Anflug und Landung | Schiffskarte in der Einsatzplanung mit Stil, Anflugart und Landen/Kreisen samt Tooltip | Einsatz mit Landeanflug, Schiff vor GO auswählen | offen |
| `lz_soll_ist` | 11 Anflug und Landung | Gewünschte und tatsächliche Landezone mit Streukreis | Landezone setzen, Anflug starten, nach der Landung aufnehmen | offen |
| `flugabwehr_meldung` | 11 Anflug und Landung | Treffer oder Abbruchmeldung der Flugabwehr beim Anflug, Hagel/Donnerkeil im Bild | Karte mit Flugabwehrstellung anfliegen (z. B. GM02) | offen |
| `taktik_hud_uebersicht` | 12 Einsatz: Steuerung und Befehle | Einsatz-HUD: Kopfzeile, Truppkarten, Befehlsfeld #16 mit Tastenkappen, Mission Control #18 | Einsatz starten, Trupp per Doppelklick wählen | offen |
| `befehlsfeld_feuerregeln` | 12 Einsatz: Steuerung und Befehle | Nahaufnahme Befehlsfeld (Bewegen … Ausführen, Ziel/Leeren/Löschen/Ordnen), Feuerregeln FH/AF/FF/UN und Haltung VORS/NORM/OFF | Im Einsatz Trupp wählen, Ausschnitt unten aufnehmen | offen |
| `wegpunkt_kontextmenue` | 12 Einsatz: Steuerung und Befehle | Rechtsklick-Menü am Wegpunkt: Bewegen, Verteidigen, Angreifen, Flankieren, Einnehmen, Löschen | Plan an, Trupp wählen, Rechtsklick auf Boden | offen |
| `plan_vorschau_go` | 12 Einsatz: Steuerung und Befehle | Mehrere Wegpunkte mit Weglinie vor dem Ausführen | Umschalt+Rechtsklick mehrmals, vor G aufnehmen | offen |
| `flaechenbefehl_rahmen` | 12 Einsatz: Steuerung und Befehle | Rechte Maustaste gezogen: Rahmen und Menü für Flächenbefehle | Trupp wählen, mit rechter Maustaste ein Rechteck ziehen | offen |
| `hex_hoehe_gitter` | 13 Gelände, Sicht, Deckung | Hügeliges Gelände mit eingeschaltetem Hexgitter, Hangkanten sichtbar | Landschaft an (Einstellungen), im Einsatz H drücken, Hang ins Bild nehmen | offen |
| `gelaende_hex_vs_landschaft` | 13 Gelände, Sicht, Deckung | Dieselbe Szene zweimal: Hexfelder gegenüber Landschaft mit Gitter | Esc → Einstellungen → „Gelände: Landschaft“ umschalten, beide Zustände aufnehmen | offen |
| `fog_of_war_blackout` | 13 Gelände, Sicht, Deckung | Einsatz mit Blackout: unerkundete Bereiche schwarz, Sichtkegel der eigenen Leute | Einstellungen → Sichtnebel „Blackout“, Einsatz starten | offen |
| `sichtlinie_feuersektor` | 13 Gelände, Sicht, Deckung | Sichtlinien (L) und Feuersektoren (C) eingeschaltet, Trupp in DEF 360 | Im Einsatz Trupp halten lassen, L und C drücken | offen |
| `gefecht_unterdrueckt` | 14 Treffer und Schaden | Feuergefecht mit Zustand „Niedergehalten“ oder „Festgenagelt“ an einer Truppkarte und Treffermeldung | Im Einsatz einen Trupp in offenes Gelände gegen eine Gegnerstellung schicken | offen |
| `tuer_interaktion` | 15 Ziele und Einsatzende | Trupp an einer Tür, Interaktion „B“ verfügbar | Polisa betreten, Trupp an eine Tür führen | offen |
| `evakuieren_knopf` | 15 Ziele und Einsatzende | Trupp in der Landezone am Schiff, Knopf „Evakuieren · Einsatz abbrechen“ aktiv | Im Einsatz alle Trupps zum gelandeten Schiff führen und wählen | offen |
| `meldungen_randpfeile` | 15 Ziele und Einsatzende | Gefahrmeldung oben, Randpfeil für einen Trupp außerhalb des Bildes, Sprechblase | Im Einsatz Kamera vom Trupp wegdrehen, während er Kontakt hat | offen |
| `person_liegt_sanitaeter` | 16 Verwundung und Verlust | Liegende Person (Truppkarte gedimmt, Knopf „Aufgeben“), Sanitäter läuft heran | Einsatz mit Sanitäter im Trupp, nach Beschuss | offen |
| `debrief_verwundet_rueckzug` | 16 Verwundung und Verlust | Debrief „Rückzug · Auftrag bleibt offen“ mit Personenkarte „Verwundet (mittel) · Ausfall 15:00“ | Im Einsatz nach einem Ausfall evakuieren, heimkehren | offen |
| `raumkampf_erstbegegnung` | 17 Raumkampf | Orbitbegegnung: feindliche Cutlass, bedrängte Buccaneer, Aktionen Angreifen/Retten/Rückzug | Kampagne, Auftrag 5 annehmen und nach Fernwacht fliegen | offen |
| `esc_speichern_ausstieg` | 18 Speichern | Esc-Rückfrage mit „Speichern und zum Hauptmenü“, „Ohne Speichern …“, „Zurück zum Spielmenü“ | In der Kampagne mit ungespeicherten Änderungen Esc → Hauptmenü | offen |
| `mp_lobby_setup` | 19 Mehrspieler | Lobby „Spieler / Team / Map“ mit Teammodus, Spielerplätzen und Verbindungsart | Freies Spiel → Mehrspieler | offen |
| `mp_lobby_host_bereit` | 19 Mehrspieler | Gehostete Lobby mit Spielerliste, Zuordnung und Bereit-Knopf | Zwei Instanzen starten: eine Host, eine Join 127.0.0.1:7777 | offen |
| `mp_karten_zustimmung` | 19 Mehrspieler | Kartenzustimmung mit Hash und Größe | Client ohne passende Karte beitreten lassen (z. B. Editor-Testkarte beim Host) | offen |
| `editor_bauteile_setzen` | 20 Karteneditor | Editor mit Werkzeugleiste 1–6, Fenster „Bauteile“ und Eigenschaftsfeld | Hauptmenü → Editor, Taste 1 | offen |
| `editor_marker_auftrag` | 20 Karteneditor | Fenster „Marker“ bzw. „Auftrag“ mit Interaktions-Bindung und Patrouille | Editor → Leiste „Marker“ / „Auftrag“, Marker wählen | offen |
| `editor_pruefen_overlay` | 20 Karteneditor | „Prüfen“ mit eingeblendeten Kachelwerten und Statuszeile „Mehrspieler-Karte“ | Editor → Leiste „Prüfen“, Kachelwerte einblenden | offen |
| `einstellungen_hauptmenue` | 21 Einstellungen | Einstellungen mit Anzeige, Audio, Tastenliste und Spiel (Sichtnebel, Respawns, Autosave, Funk) | Hauptmenü → Einstellungen | offen |
