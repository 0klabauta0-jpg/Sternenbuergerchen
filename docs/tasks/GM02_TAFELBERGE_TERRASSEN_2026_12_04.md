# GM02 · Dunkle Tafelberge und helle Rampen

Relaisgrat, das Forschungslabor und der gemeinsame Missionsausschnitt verwenden künftig freistehende dunkle Tafelberge im dreifachen Grundmaß. Kurze begehbare Übergänge gehören an helle Geländekanten. Die Grundkarte und die schrittweise Kampagnenmigration sind in [Geländehöhen](../dev/terrain_height_hill_rules.md), [Terrain-Wahrheit](../dev/terrain_truth_visual_audit_contract.md) und der [regionalen Vorgängerrevision](PLANETEN_KLIPPEN_15_2026_12_04.md) dokumentiert.

Die Kartendaten behalten die Hoheit über Modellhüllen, Begehbarkeit und LOS. Abnahme über Landedecks, normale Missionsmarker und Patrolpfade, die neue Rampenroute sowie den exakten Checkpoint-Fingerprint der früheren Karte. Das gelandete Schiff, bestehende Requisiten und der alte Ablauf bleiben rechnerisch an den bisherigen Standpunkten.

## Aktiver Stand

Die beiden dunklen Tafelberge stehen auf Stufe 0 bei `(62,31)` in Richtung Forschungsgebiet und `(76,113)` am südlichen Fuß des Relaisgrats. Unter ihren Hüllen ersetzen sie ausschließlich vorhandene kleinere natürliche Felsen. Das importierte Modell ist gleichmäßig über alle Achsen skaliert und misst 16,263 × 8,933 × 16,011 WE. Jeder Tafelberg hat 313 blockierte Hexzellen. Der Sichtblocker verwendet die bestehende Registry-Kategorie 3. Beide Modelle halten Abstand zu den vier aus dem Runtime-Owner geladenen Aufzug- und Gebäudehüllen.

Die hellen Rampen beginnen westlich bei `(64,73)` und `(63,74)` und steigen ostwärts zur Stufe 2. Die südlichen Zugänge starten bei `(83,101)` und `(84,101)` und steigen nordwärts. Die 12 neuen Verbindungskanten sind im Registry-Test in beiden Richtungen begehbar. Der reguläre Verifier belegt 39 Prüfungen inklusive Mission und Patrolpfaden. 28 Deck- und Historienchecks bestanden. Der unmittelbare frühere Registry-Fingerprint lautet `099add0b859c911f323ad3061872bea2f79805da3708b37603c0c90a1250f7d8` und wird durch die gespeicherte Rückwärtsdatei exakt wiederhergestellt.

Reproduktion aus der GM02-Karte von `dcbbd618c` mit `python scripts/tools/place_regional_plateau_paths.py QUELLE KARTEN HISTORIE --map Ground_Mission02_128x128`. `field_scale_regional_verifier.gd` belegt die legalen Kanten und den früheren Fingerprint. `ground_mission02_relay_ridge_verifier.gd` prüft die tatsächlichen Missions- und Patrolpfade sowie die freigehaltenen Aufzug- und Gebäudehüllen.
