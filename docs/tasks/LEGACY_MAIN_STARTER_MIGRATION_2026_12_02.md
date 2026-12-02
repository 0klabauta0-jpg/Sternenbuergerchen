# Historischen Main-Starter beim Fortsetzen erkennen

## Ziel und Ursache
Ein tatsächlich mit Main `639a49d65` gespeicherter Heimatstand enthält den Starter `Dropship 1`. Der enge Migrationsvertrag erkennt nur seinen späteren Anzeigenamen `Entermesser 1`; dadurch fehlt beim Fortsetzen die autoritative `model_id` für die bereits optisch als Cutlass dargestellte Maschine.

## Umfang und Vertrag
Nur diese beiden konkreten Namen für die ansonsten vollständig unveränderte historische Starterdefinition erlauben. Hauptschiff und erstes Fleet-Schiff müssen weiterhin exakt dieselbe bekannte Definition tragen. Fremde Schiffe, abweichende Felder und widersprüchliche Kopien dürfen nicht migriert werden. Kein genereller Modellwechsel, keine Änderung an Speichern anderer Schiffe. Besitzer bleibt `campaign_start_configuration`.

## Prüfung und Risiko
Authentischen historischen Fixture und die exakte Umbenennung positiv prüfen; fremde Namen, abweichende Definitionen und andere Schiffstypen negativ ohne Mutation. Anschließend echten Home-Continue samt Speichern im Wegwerfprofil ausführen. Die Datei wird parallel für H1 bearbeitet: nur diesen getrennten Hunk übernehmen und bewusst zusammenführen.

## Ergebnis
Rotlauf: authentischer Starter wurde nicht erkannt (5/2). Der enge Fix ergänzt nur `Dropship 1` als zweite bekannte vollständige Definition und verlangt weiterhin identische Haupt-/Fleetkopien. Grünlauf 7/0 ohne Fehler-/Warnzeilen; vorhandener vollständiger `main_legacy_checkpoint_verifier.gd` besteht nach echtem Laden und erneutem Speichern im Wegwerfprofil, Exit 0. Der Lauf meldet zwei bekannte UID-Fallbackwarnungen der Homebase-Szenen sowie die reguläre Windbruch-Migrationsmeldung; keine Enginefehler. Vor Fix war der gleiche End-to-End-Lauf auf Basis und Kandidat fehlgeschlagen.

Unabhängiger Integrationsnachlauf im eigenen Temp-Profil: spezifische Migration 7/0 ohne Warnungen; echter historischer Main-Continue lädt und speichert erfolgreich (`MAIN_LEGACY_CHECKPOINT_PASS`), Exit 0, zwei bekannte UID-Fallbackwarnungen und der Windbruch-Migrationshinweis, keine Enginefehler/Objektreste. Damit ist der zuvor auf Basis und Kandidat fehlgeschlagene konkrete Altstand erneut erfolgreich geprüft.
