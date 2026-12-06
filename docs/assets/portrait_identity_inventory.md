# Portrait Identity Inventory

## Zweck
TASK_233 stellt einen stabilen Portrait-Katalog fuer das Start-Roster bereit.
Seit dem Portraetpass 05.11.2026 zeigen die bestehenden 42 IDs ein gemeinsames
illustriertes Frontier-Ensemble. Produktive Bildreferenzen sind ausschliesslich
projektlokale `res://`-Pfade; UI-Skripte skalieren in feste Zielrechtecke.

## Aktive Atlasquellen, 05.11.2026
- Quelle: `res://Assets/curated/portraits/frontier_20261105/`
- Aktive Viererboegen: 11
- Abmessungen je Originalbogen: 1254x1254 RGB; je exakter Quadrant: 627x627
- Regionen: 44 AtlasTexture-Ressourcen, 42 stabile Katalog-IDs und zwei Reserven
- Kein Cropping/Resampling der PNGs; Originale bytegleich ins Projekt kopiert.
- Prompts, SHA-256, Herkunft und Sichturteil: `art/portraits_20261105/manifest.json`
- Bekannte IDs priorisieren aktuelle Bilder; alte explizite Pfade werden ohne
  Saveaenderung lesend als `legacy_paths` zum selben bisherigen ID-Eintrag erkannt.
- Standardkatalog pro Prozess gecacht, Rueckgaben tief kopiert. Customkataloge
  lesen frisch; `clear_cache_for_tests()` setzt nur den abgeleiteten Cache zurueck.

## Porträts aus einem Guss, 06.12.2026
- Neue Bögen `crew_m`, `crew_n`, `crew_o` unter `res://Assets/curated/portraits/frontier_20261206/` mit 12 IDs `char_portrait_049`–`060`. Sie sind im Stil von `crew_a` gemalt, Uniform und Hintergrund variieren nach Rolle.
- Anja Voss trägt jetzt `049`, Tomas Ibarra `050`. Beide sind keine Rekrutierungskandidaten. Rekruten bevorzugen `051`–`060`.
- Entfernt sind der Altbestand `res://Assets/Char/` (99 PNG), die gezeichnete Revision `crew_l_drawn_20261111.png` (IDs `045`–`048`) und alle `legacy_paths`. `resolve_legacy_path` gibt unbekannte Pfade unverändert zurück; alte Spielstände werden nach Projektregel verworfen.
- Stilregeln, Herkunft und Verifier: `docs/tasks/PORTRAETS_EINHEITLICH_2026_12_06.md`, `art/portraits_20261206/manifest.json`, `scripts/tests/portrait_unified_style_verifier.gd`.

## UI-Vertrag
| Nutzung | Zielgroesse | Verhalten |
|---|---:|---|
| Character Sheet | 96x120 | `TextureRect` skaliert/croppt innerhalb des festen Blocks |
| Roster-Karte | 64x64 | Thumbnail bleibt feste Kartengroesse |
| Compact-Karte | 38x38 | Listen/Drag-Previews bleiben kompakt |

## Katalogfelder
- `id`: stabile Portrait-ID, z.B. `char_portrait_001`
- `path`: loadbarer `res://Assets/curated/portraits/frontier_20261105/portraits/...tres`-Pfad
- `width`, `height`, `bytes`: Inventarwerte der AtlasTexture-Region/Ressource
- `sheet_path`, `sheet_sha256`, `region`: zugeordnetes Original und exakte Region
- `legacy_paths`: erhaltener alter PNG-Pfad derselben bestehenden ID
- `candidate`: fuer Start-Roster geeignet
- `tags`: optionale Rollen-/Identity-Hinweise wie `medic`, `pilot`, `leader`, `cybernetic`
- `diagnostics`: sichtbare Hinweise fuer grosse Quellen oder spaetere Crop-Arbeit

## Start-Roster-Anbindung
`scripts/meta/start_roster_generator.gd` fragt den Katalog deterministisch nach einer Seed-Zuweisung. Jede generierte Einheit bekommt `portrait_id` und `portrait_path`. Der Katalogresolver priorisiert die stabile ID, danach einen bekannten Legacy-Alias, danach einen expliziten loadbaren res-Pfad und zuletzt das bestehende Fallback. Die Savedaten werden dadurch nicht umgeschrieben.

## Offene Sichtpruefung
- Character Sheet mit mehreren Portraits oeffnen.
- Homebase-Roster mit 20 bis 30 Karten scrollen.
- FOB-Listen/Drag-Previews auf grosse PNG-Quellen pruefen.
