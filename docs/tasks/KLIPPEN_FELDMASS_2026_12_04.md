# Klippendetails am aktuellen Figurenmaß

## Ziel und Ursache

Nach der Umstellung der Einsatzfiguren auf 1,1632 Welteinheiten je Meter nutzt die prozedurale Klippe für Geröll und Sandsaum noch 0,2908. Die sichtbaren Wandkacheln deklarieren drei Meter und werden mit drei Welteinheiten auf das Relief projiziert.

## Umfang und Abnahme

- Kestrel, Windbruch und Relaisgrat verwenden den regionalen Klippenpfad. Beide Darstellungen berücksichtigen das aktuelle Feldmaß für Sandsaum, Wandtextur und Geröll am Klippenfuß. Geröll ist reine Darstellung. Sein Umfang bleibt neben den Standkreisen begehbarer Felder begrenzt.
- Aschentals importiertes Referenzrelief verwendet bereits den Feldmaßstab. GM01 besitzt eine eigene Felslandschaft. Beide dienen als Gegenprobe für bereits kalibrierte oder eigenständig autorisierte Pfade.
- Kartenhöhen, Rampen, Deckung, Sicht und Hexbewegung bleiben in den bestehenden Daten und der TerrainRegistry. Die Außenkulisse hat bereits das Feldmaß und die lokalen Landmarken behalten ihre registrierten Grundrisse.

Grundlagen sind der [Geländevertrag](../dev/terrain_truth_visual_audit_contract.md), der [Referenzlandschaftsbeleg](ASCHENTAL_REFERENZLANDSCHAFT_2026_12_03.md), die [Kartenmaßketten](KARTEN_ASSET_MASSSTAB_2026_12_03.md) und der [Stilguide](../../STILGUIDE.md).

Prüfpfade sind `cliff_foot_verifier.gd`, `cliff_wall_texture_verifier.gd` und der bestehende Klippen-Aufnahmeprüfer. Betroffen sind das Frontier-Materialprofil, der Bodenshader, der Klippen-Geröllverteiler und seine Renderer-Aufrufer. Offener Abnahmepunkt ist die Sichtwirkung des größeren Details im regulären Spielzoom.

## Technischer Befund

| Pfad | Maßkette und Aufstellung |
| --- | --- |
| Aschental | Der Referenzrenderer lädt `art/aschental_reference/terrain.scn` und das zugehörige Höhenfeld. Der Kartenfaktor 1,1632 ist bereits eingerechnet. Die Spielkarte teilt die 0,75 hohe Stufe und ihre expliziten Rampen mit der Registry. |
| Kestrel, Windbruch und Relaisgrat | Standardmäßig rundet das Landschaftshöhenfeld die Höhensprünge der bestehenden 0,75 hohen Kartenstufe aus. Ohne Landschaftsmodus bleiben die regionalen Hex-Klippenwände aktiv. Beide beziehen die Details aus dem Frontier-Profil. Der reale Windbruch-Abschnitt (138, 68) → (138, 69) überbrückt sechs Stufen, entsprechend 4,50 Welteinheiten bzw. 3,87 m. |
| GM01 | Eigene Felsgruppen und Kappen auf einer 0,50 hohen Kartenstufe. Foto und Verifier erfassen den eigenen Aufbau, bei dem der regionale Geröllverteiler inaktiv ist. |
| Geröll und Saum | Der Sandsaum wächst von 0,23264 auf 0,93056 Welteinheiten. Die Wandkachel wiederholt sich nach 3,4896 Welteinheiten. Im Prüfausschnitt erreichen die Steine im Landschaftsmodus 0,465 Welteinheiten Durchmesser. In den schmalen Randstreifen der Hexdarstellung sind es 0,286. |

Die Landschaftsringe außerhalb der Karten sind bereits mit dem Feldmaß kalibriert. Lokale Landmarken werden anhand der vorhandenen gesperrten Hexe eingepasst. Eine Änderung der Höhe einer tatsächlich gespielten Klippe erfordert eine neue Kartenrevision mit Aufmaß für Rampen, Weg, Deckung, Sicht und benachbarte Platzierungen.

## Prüfung und Restinventar

Godot 4.6.2 im isolierten Profil. Die Klippenfußprüfung besteht 55 Prüfungen einschließlich Maße, Standkreise, deterministische Platzierung, Kollisionsknoten und identische Wandpunkte. Die Wandtexturprüfung besteht 13 Prüfungen. Die native Nahaufnahme `Sternenbuergerchen-Klippen-Feldmass-20261204-Detail/windbruch_nah.png` zeigt den kalibrierten Saum und das Geröll an der hohen Wand neben einem Feldgenerator (1280 × 720, Forward+ D3D12). Der Standardblick erwischte noch laufenden Aufbau angrenzender Geländestücke und eignet sich daher nur zur Diagnose. Ein durchgehend geladener Vorher/Nachher-Vergleich mit Figuren bleibt offen.

- **Heimatbasis.** `maps/base_interior_navigation.json` lädt Habitat und Werkhalle aus `Assets/curated/base_access_20261109` mit Faktor 0,55. Das separat geladene Tankmodul nutzt 0,35. Die nativen Hüllen messen 3,795 × 1,653 × 3,905, 5,775 × 2,310 × 3,823 und 1,638 × 0,935 × 1,134 Welteinheiten. Die eingebauten Möbel sind Teil der zusammengeführten Raum-Meshes. Der Kartenautor prüft die Platzhülle und die Wegkanten mit Körperbreite 0,36 und Körperhöhe 0,65 auf dem 0,25er Basisraster. Der Basiskapazitätsprüfer besteht 169 Prüfungen einschließlich erreichbarer Betten und Pads. Einzelhöhen fest verbauter Möbel und Türlichten sind damit noch nicht vermessen.
- **Interne Stationskarten 64 und 192.** Zehn Kenney-Typen für Stühle, Tische, Computer und Container stehen auf 10 bzw. 90 gesperrten Hexen. Der aktive Renderer liest `data/terrain_3d_asset_mapping.json` und die Objekttransformation aus der Karte. Die 64er Stichprobe verwendet Faktor 0,90. Stühle sind 0,495, Tische 0,360–0,540, Computer 0,447–0,595 und Container 0,540–0,810 Welteinheiten hoch. Untersuchte Hüllen reichen in X/Z von 0,27 × 0,315 bis 0,734 × 1,117. Der breite Layoutprüfer meldet 26 bestandene und acht fehlgeschlagene Prüfungen für Zielzellen, alte Rohrpositionen und den früheren Nordtürzugang. Die Geländekorrektur verändert diese Karten- und Registrypfade nicht. Für die überbreite Tischhülle und die Spielwege fehlt eine Neuautorierung der internen Karten.
- **Fernwacht / Orbit.** `maps/distress_orbit.json` führt die Cutlass und Buccaneer als Begegnungsschiffe. Der Orbitansicht-Prüfer besteht 13 Prüfungen. Die zwei separat von Polisa geladenen Dekorringe werden aus `ring.glb` am Wellenradius projiziert, bei 34 Welteinheiten Radius je Ring plus Befestigungen. Stationsräume lesen das dortige Decklayout. Eine Messung der importierten Polisa-Räume und ihrer eigenen Kontaktflächen gehört zum gesonderten Polisar-Arbeitsstand.
