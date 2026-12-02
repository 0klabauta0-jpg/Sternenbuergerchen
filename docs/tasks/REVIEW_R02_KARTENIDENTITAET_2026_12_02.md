# R02/R09: Multiplayer-Kartenidentitaet und Startindex

## Ziel und Ursache
Clients sollen installierte Host-Karten auch bei unterschiedlicher lokaler Vorauswahl finden. Die Session sucht bislang nur die Vorauswahl und alte Transferpfade. `MultiplayerWorldRuntime.configure` laedt beim Initialisieren ausserdem alle nicht explizit gelisteten Karten-JSONs zur Erkennung.

## Umfang und Nichtziele
Identitaet nur aus einem vertrauenswuerdigen lokalen Produktkatalog aufloesen, den passenden lokalen Inhalt mit frischem Hash bestaetigen; empfangene Dateipfade nicht als lokale Leseziele akzeptieren. Existierende Zustimmung fuer kleine Karten sowie Sperre fuer fehlende oder falsche grosse Karten bewahren. Dynamisch gefundene kompatible Zusatzorte auf Anforderung erreichbar halten.

## Grundlagen
Arbeitsplan 02.12.2026 Paket 4, `docs/dev/multiplayer_world_runtime_contract.md`, `scripts/multiplayer/multiplayer_map_manifest.gd`.

## Akzeptanz
Host Satellit/Client GM01 und umgekehrt: echte Lobbys bis READY, gleiche Mission, erster Auftrag. Falscher Hash und fehlende Datei abgewiesen; unveraendertes Angebot loest keine erneute Vollpruefung aus. Kalt-/Warmstart: Dateioeffnungen zaehlen; Zusatz-JSONs werden nur bei Bedarf geparst. Zusatzort und vorhandene Identitaets-/ENet-Pruefer bleiben nutzbar.

## Betroffene Dateien und Pruefung
`scripts/multiplayer/multiplayer_session.gd`, `scripts/multiplayer/multiplayer_world_runtime.gd`, `scripts/mission/productive_ground_maps.gd`, gezielter Verifier; `review_n1_product_map_identity_verifier`, `review_n3_manifest_identity_cache_verifier`, `shared_team_multimap_enet_verifier`. Isoliertes Profil und serielle Godot-Laufe.

## Risiken
Kartenname und Dateiname sind nicht gleich; IDs muessten exakt zum Manifest-Contract passen. Ein statischer Index muss mit Karteninhalt abgeglichen werden. Unbekannte oder manipulierte Karten duerfen kein `known` erhalten; kompatible Zusatzorte duerfen durch Lazy-Initialisierung nicht unerreichbar werden.

## Kandidat und lokale Belege 02.12.2026
- Basis `51295e95b`. Die Session ermittelt Produktkandidaten aus den fest vorgegebenen lokalen `PLAYABLE`-Pfaden anhand von Manifest-ID, Dateinamen und drei expliziten Namen-Ausnahmen. Das empfangene Manifest liefert keinen lokalen Pfad. `check_local_map` berechnet fuer einen Kandidaten weiterhin die frische Identitaet und den Hash. Unveraenderte `too_large_for_transfer`-Angebote werden wie die anderen unveraenderten Angebote nicht nochmals voll geprueft.
- Der Weltbesitzer initialisiert nur die expliziten Produktpfade. Bei explizitem Oeffnen wird eine zusaetzliche lokale JSON-Karte einzeln geprueft; bei empfangenem unbekanntem Ort werden Zusatzdateien erst dann entdeckt. Der Lesezaehler erfasst tatsaechlich angestoßene Zusatz-JSON-Aufrufe. Die Manifest-IDs aller 15 expliziten `PLAYABLE`-Dateien wurden gegen ihre JSON-`map_name`-Felder per lokalem Python-Abgleich untersucht; drei weichen vom Dateinamen ab und sind im Index abgebildet. Der Index muss bei kuenftig geaendertem Karten-`map_name` aktualisiert werden.
- Gezielt vorher: 5/9 Assertions, vier erwartete Fehlschlaege bei beiden unterschiedlichen Vorauswahlen, Wiederholung des grossen Angebots und Startindex. Nachher `review_r02_map_selection_verifier`: **17/0**, Prozess 0, keine Fehler-/Leckzeilen. Je Richtung Host Satellit/Client GM01 und umgekehrt lokale Identitaet `known`, falscher Hash und unbekannte Identitaet gesperrt, unveraenderte Angebote keine weiteren Manifest-Lesevorgaenge. Zwei `configure`-Aufrufe: jeweils **0** Zusatz-JSONs; eine gezielt angeforderte Zusatzkarte: **1**; ungueltiger Pfad: **0**. Die Erreichbarkeit hier betrifft die lokale Validierung; ein echter zusaetzlicher *dynamisch entdeckter* Ort ueber ENet ist noch nicht belegt.
- `review_r02_different_selection_enet_verifier`: **24/0**, Exit 0: zwei echte Koop-Lobbys in beiden Richtungen, Hostkarte auf beiden Seiten, Orts-READY und ein vom Host akzeptierter `hold_position`-Befehl. Dieser Szenenlauf ist wegen fehlender Frachtcontainer-/Soldatenmodelltexturen und je zwei Skriptfehlern in `place_reference_dressing.gd:80` und `terrain_map_3d_view.gd:19234` kein sauberer Gesamtbeleg. Erste Testversionen scheiterten wegen Testaufbau (zuerst Team ohne zugeordnete eigene Einheit, danach gemeinsames Team im Versus-Modus); die nun genutzte Koop-Anordnung entspricht dem bestehenden Mehrspielerpruefer.
- `review_n3_manifest_identity_cache_verifier`: **17/0**, Exit 0, keine Fehler-/Leckzeilen. `review_n1_product_map_identity_verifier`: **57/0**, Exit 0, 75 Fehler-/Leckzeilen, darunter acht Skriptfehler aus der fehlenden Frachtcontainer-Modellabhaengigkeit. `shared_team_multimap_enet_verifier`: **113/0**, Exit 0, 97 Fehler-/Leckzeilen, keine Skriptfehler; zahlreiche fehlende Modelltexturen. Beide Szenenpruefer sind damit nur Teilbelege. Der N1-Pruefer deckt die Ablehnung einer lokal fehlenden grossen Karte und falscher Hashes ab und oeffnet einen zweiten grossen Produktort.
- Vollprotokolle: `%TEMP%/sb_r02_maps_green/engine.log`, `sb_r02_enet_green3/engine.log`, `sb_r02_n3/engine.log`, `sb_r02_n1/engine.log`, `sb_r02_multimap/engine.log`. Funktionale Tests liefen unter Last parallel zu anderen Funktionstests; keine verwertbare isolierte Vorher/Nachher-Zeitmessung. Strenge Gesamtfreigabe, belegte dynamische Zusatzort-ENet-Runde und isolierte Leistungsmessung bleiben offen.
