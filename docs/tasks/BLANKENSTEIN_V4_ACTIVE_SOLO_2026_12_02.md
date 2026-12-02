# Blankenstein: V4-Einsatzstand im Solo-Scope

## Ziel und Ursache
Ein laufender V4-Einsatz soll im eigenen, an Heimatstand, Systemfassung, Kampagnenlauf und echte Runtime gebundenen Slot gesichert und nach Prozessneustart unverfälscht restauriert werden. Bisher lesen Capture, Bootstrap und World-/Scene-Preflight fest den Introduction-Heimatstand und die Flottenkonstruktion setzt V2 voraus. Ein einzelner umgebogener Dateipfad würde V2 und V4 falsch koppeln.

## Umfang und Nichtziele
Zuerst den unveränderten echten Einzelspielerweg bis zur Einsatzkarte im isolierten Profil untersuchen. Anschließend erforderliche Scope-, Besitzer-, Capture-, Validierungs-, Store- und Restorebindungen zusammenführen. Introduction- und Team-Slots dürfen weder gelesen noch geschrieben werden. Keine reguläre Menüfreigabe, KI-/Teambasis oder simulierte körperliche Spielereignisse als Ersatz für echte Reise und echte Niederlage.

## Verträge und Besitzer
`docs/ARCHITECTURE.md`, `docs/dev/orbit_quantum_travel_contract.md`, `docs/tasks/BLANKENSTEIN_LIVE_HOME_CAPTURE_2026_12_02.md`, CampaignStart, SimulationRoot, Runtimeadapter und die bestehenden Active-Owner- und Transaktionsvalidatoren. UI bleibt Befehlssender.

## Akzeptanz und Prüfung
Echter V4-New, normaler Flug und Einsatz, Active-Save und separater Continue mit identischer Person, Schiff, Lauf, Karten- und Spielzustand; zweite Sicherung; konkurrierende und beschädigte Fremd-/Altstände fail-closed; Introduction-Dateien vor/nach hashgleich. Ein echter Totalverlust mit anschließendem Neustart muss unabhängig geprüft werden. V2-Regressionsprüfungen im getrennten Testprofil. Kein Menü vor diesen Nachweisen.

## Betroffene Dateien, Risiken und offene Punkte
Missions-Capture/Bootstrap/World-/Scene-Preflight, Kampagnenstart, registrierte Scope-Locks, Active-Store und gezielte Verifier. Bestehende Active-Validatoren enthalten weitere reale Einschränkungen (ein Schiff, vollständiger Kader, keine Luftgegner); diese gelten unverändert, bis separat sicher umgesetzt. V4-Home-/Loss-Kette und Solo-/Team-Owner-Vertrag müssen bereits vorhanden und korrekt gebunden sein.

## Erste echte Wegeprobe
`review_v4_real_route_probe.gd` startet den bestehenden realen Boarding-/Reise-/Missionsfahrer ausdrücklich im isolierten V4-Slot. Auf echtem Kampagnenflow, ohne Positions-, Treibstoff-, HP- oder Zeitmanipulation: **40/0** von der Basis über normales Boarding, Start, Quantum-Abbruch und Neustart, Orbitalanflug, tatsächliche Landung und Mannschaftsweg zurück zum Schiff. Kein Active-Save, keine visuelle Abnahme, kein physischer Totalverlust. Zwei bestehende UID-Fallbacks und eine ObjectDB-Leakwarnung bei Testende; Log `%TEMP%/sb_v4_real_route_probe.log`. Active- und Intro-Speichersicherheit ist damit nicht bewiesen.
