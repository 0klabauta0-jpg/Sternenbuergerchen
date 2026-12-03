# Polisar: Übernommene Person gemeinsam zum Schiff bringen

## Ziel und Beobachtung

Eine Person wartet nach dem Ausfall auf Polisar. Nach der Übernahme soll die vollständige Besatzung mit dem regulären Aufsitzbefehl zum gelandeten Schiff laufen können. In der Reproduktion mit Pilot am Boden bleibt der Befehl nach der Landung und Übernahme offen. Mindestens eine weitere Person bleibt außerhalb der Einstiegsreichweite.

## Umfang und Zuständigkeit

Der TacticalController beauftragt nur die Besatzung des ausgewählten Schiffs. SimulationRoot plant die Wege und bleibt für Bodenpräsenz, Belegung und die gemeinsame Aufnahme zuständig. Der bestehende Kampagnenablauf bestätigt die Übernahme beim Abflug. Sie ändert sich durch die Annäherung allein nicht. Grundlage sind `docs/dev/campaign_casualty_retreat_contract.md`, `docs/dev/hex_grid_v1_contract.md` und `docs/tasks/POLISAR_LANDUNG_2026_12_03.md`.

## Abnahme

- Regulärer Kampagnenflug, tatsächliche Landung auf Deck 01, Ausstieg, Übernahme, Aufsitzen und Rückflug bis zum Ausstieg an der Heimatbasis. Der Prüfer stellt nur den vorherigen Ausfall und das Reifen der Uhr her.
- Solange eine übernommene Person am Boden bleibt, muss der Abflug sauber abgelehnt werden. Nach dem Abflug sind gebundene Person, Ausfallzähler und Grundausstattung konsistent.
- Der bestehende Hex-Rückkehrbefehl und Piloten an Bord bleiben prüfbar. Die Arbeit betrifft den Rückweg zum Schiff und den bestehenden Abholprüfer. Tragen und Spielstandschema sind nicht Teil dieses Tasks.

## Ursache und Korrektur

Der Ausstiegs-Pilot stand bereits am Zugang. Die gemeinsame Annäherung wies seinen belegten Platz einem anderen Besatzungsmitglied zu und schickte den Piloten auf eine Zelle hinter der wartenden Person am Zugang. Der Pilot meldete `unreachable_target`, das andere Besatzungsmitglied wartete auf `target_occupied`. Die Übernommene selbst erreichte die Stationseinstiegszone regulär.

Beim Aufsitzbefehl auf Polisar halten Besatzungsmitglieder in Einstiegsreichweite ihre Zellen besetzt. SimulationRoot plant die übrigen Ziele auf freien Zellen. Wenn diese Aufteilung keinen Platz zulässt, bleibt der bisherige gemeinsame Annäherungsplan verfügbar. Die tatsächliche Aufnahme prüft weiterhin die gesamte Besatzung und die Erreichbarkeit auf derselben Bodenkomponente.

## Spielprüfung vom 03.12.2026

- Main `4ed2b92ce`, Godot 4.6.2: nach über 90 Sekunden blieb eine Person außerhalb der Reichweite. Der Pilotenweg endete als `unreachable_target`. Der reproduzierte Flug enthält echte Landung, Ausstieg, Stationsübernahme und Aufsitzbefehl.
- Godot 4.6.2, Forward+/D3D12 bei 1280 × 720, isoliertes Spielprofil: Nach der Übernahme läuft die Wartende mit der Besatzung zum Schiff. Gemeinsam an Bord, Abflug, Quantenflug, Heimatlandung und Ausstieg bestanden. Im Gegenlauf verweigert derselbe Abflugpfad den Start ohne die übernommene Person. **89 Prüfungen, 0 Fehler**. Die Warnung `base_checkpoint_owner_unbound` trat beim automatischen Speicherversuch im Heimübergang auf. Dieser Lauf belegt die Bewegung und Abholung bis zum Ausstieg.
- Personalstatus, Grundausstattung und separates Speichern/Fortsetzen der Abgeholten: P2–P8 **101/0**. Der bestehende Hex-Interaktionsprüfer mit dem allgemeinen Rückkehrbefehl besteht **58/0**. Alle drei Prüfprozesse endeten mit Exit 0 ohne Script- oder Enginefehler. Protokolle unter `E:/sb-verification-20261203/sb_polisar_pickup_20261203/`, insbesondere `trace.log`, `native-final.log`, `other.log` und `hex-return-contract.log`.
