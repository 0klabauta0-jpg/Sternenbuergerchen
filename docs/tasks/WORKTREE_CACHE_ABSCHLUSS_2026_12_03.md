# Arbeitskopien abschließen und Godot-Testcache begrenzen

## Ziel und Ursache

Kurzlebige Arbeitskopien nach integrierter und gesicherter Arbeit austragen. Der bisherige Review-Runner verlinkt den kompletten Cache auf eine Testkopie innerhalb desselben Caches. Eine Kopie, die solchen Junctions folgt, kann den Testbaum in sich selbst verschachteln. Im Speicherinventar lagen in einer solchen Ablage 32 Ebenen und rund 39,5 GiB logische Dateigröße.

## Umfang

- Arbeitsregeln in `AGENTS.md` und `docs/CODEX_RULES.md` um den Worktree-Abschluss und den Ausschluss generierter Dateien bei Testkopien ergänzen.
- Isolierte Reviews und Completion-Snapshots auf den eigentlichen Importcache begrenzen.
- Vorhandene Ablagen in einer lokalen Löschliste erfassen. Lokale Quellen, Nachweise und Spielstände separat sichten beziehungsweise sichern.

## Abnahme

- Auf Windows öffnet der isolierte Runner importierte Ressourcen und verwendet ein eigenes Godot-Benutzerprofil. Die Quellkonfiguration und der geprüfte Profilstand bleiben gleich.
- Testkopien enthalten keine Verknüpfung zum gesamten Quellcache. Der eigentliche Importcache kann geteilt werden.
- Der eigene abgeschlossene Worktree wird nach dem nachgewiesenen Main-Merge ausgetragen. Der Hauptcheckout bleibt der dauerhafte Einstieg.

Der Ablauf berührt die Spielsimulation und das Speicherformat nicht. Historische Nachweise können auf alte Testablagen verweisen. Die Löschliste kennzeichnet die Ablagen mit diesem Prüfbedarf.

## Prüfläufe

- `python -B scripts/tests/test_review2_cache_isolation.py` prüft die Trennung von Importdaten, Projektcache, Metadaten und verschachtelten Junctions.
- Godot 4.6.2 unter Windows importierte eine SVG in einem frischen Testprojekt. Der normale Review-Runner lud sie aus dem vorbereiteten Importcache mit eigenem Profil. Ein zweiter Editorimport schrieb einen privaten Cache. Hashes der ursprünglichen Importdaten, Projektkonfiguration und Test-Roster blieben gleich.
- Die Messung der lokalen Ablagen und Git-Zustände liegt getrennt vom Repo als persönliche Löschliste vor. Das Verfahren prüft Dateigrößen ohne Reparse Points und kennzeichnet übernommene Revisionen.
