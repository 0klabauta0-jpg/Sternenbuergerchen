# Vormerkung: Missionscontroller, zweiter Schritt – Abläufe aufteilen (2026-12-05)

**Status:** vorgemerkt, nicht begonnen. Erst beginnen, wenn die laufenden MC-Pakete vom 05.12. auf `main` sind und der Nutzer die Playtest-Liste aus `docs/tasks/BLOCK1_SPIELBARKEIT_2026_12_05.md` gespielt und den Stand als spielbar bestätigt hat.

## Ziel / Problem

`scripts/tests/mission_tactical_sandbox_controller.gd` hat am 05.12. 36.705 Zeilen und 1.961 Funktionen. Die Aufteilung vom 30.11. bis 02.12. (`MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md`, G1–G11) hat den **Zustand** in eigene Besitzer verlagert, zum Beispiel `MissionDropshipCardsState`, `transport_next_drop_choice.gd` und `FireteamExecutionState`. Die **Abläufe** sind geblieben: Tick-Orchestrierung, Projektion der laufenden Absetzfolge, Kartenbau, Anzeige, Eingaben und Befehle. Seitdem wächst die Datei wieder (41.087 → 36.705 nach der Aufteilung, davor 35.550 vor 90 Tagen).

## Sinnhaftigkeit

- Fast jede Spielkorrektur trifft diese eine Datei. Mehrere Agenten oder Sitzungen können deshalb nicht parallel arbeiten. Am 05.12. mussten MC3–MC6, MC4 und die TIMEOUT-Zeile nacheinander laufen.
- Agenten können die Datei nicht ganz lesen. Jede Änderung beginnt mit teurer Suche.

## Umfang

Abläufe je Fachgebiet in eigene Dateien neben die vorhandenen Besitzer verlagern, zum Beispiel:
- Transport und Aufsitzen (Absetzfolge, Aufsitzen, Rückweg)
- Anflug und Folgeflugwahl (Kartenbau je Schiff, Anzeige des nächsten Flugs)
- Trupp-Befehle und Befehlszeile
- HUD- und Kartenanbindung

Der Controller bleibt ein dünner Szeneneinstieg, der Eingaben, Befehle, Lifecycle und Anzeige an die Besitzer weiterreicht. Szenenpfad, öffentliche Methoden und Signalnamen bleiben kompatibel.

## Nicht-Ziele

- Kein Umbau von CombatLoopDriver, Geländeansicht oder Meta-Layer.
- Keine Verhaltensänderung. Jede Verlagerung ist reine Struktur.

## Relevante Dokumente

`docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_2026_11_30.md` (Vorgehen, Modellwahl, Abnahmeregeln, offene Punkte wie Export-Unabhängigkeit und Hotpath-Profil), `docs/dev/runtime_script_layout_contract.md`, die Transport-, Hex-, Mehrspieler- und Speicherverträge unter `docs/dev/`.

## Akzeptanzkriterien

- Je verlagertem Ablauf ein Verhaltensbeleg vorher und nachher: Einzelspiel, ENet-Host und -Client, Datei-Continue.
- Zeilenzahl des Controllers deutlich unter 20.000 als Richtwert. Maßgeblich ist, dass eine typische Korrektur (Kartenanzeige, Aufsitzen, Befehlszeile) eine eigene Datei trifft.
- Hotpath-Profil vor und nach der Verlagerung der Tick-Orchestrierung (`AGENTS.md` §5).

## Betroffene Dateien

`scripts/tests/mission_tactical_sandbox_controller.gd`, neue Dateien unter `scripts/mission/`, Szene `scenes/tests/mission_reactivity_test.tscn` nur falls nötig.

## Lokale Prüfung

Kurze Komponentenprüfer je neuer Datei. Einmal am Ende ein Sammellauf über die Gefechts-, Transport-, Mehrspieler- und Continue-Prüfer.

## Risiken / offene Punkte

- Großer Umbau. Erst nach bestätigter Spielbarkeit beginnen, damit neue Fehler zuordenbar bleiben.
- Paralleler Ausbau am Controller während des Umbaus vermeiden, oder vorher absprechen.
- Aufwand: mehrere Tage. In Etappen mit Haltepunkten planen (`ARBEITSAUFTRAG_OPUS_RESTPUNKTE_2026_12_05.md`, Abschnitte 3–6).
