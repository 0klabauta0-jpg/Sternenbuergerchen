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

## Vergleich der Abschlusswarnung
Der gleiche echte V2-Pfad erreichte **40/0** ohne ObjectDB-Warnung. Eine erneute V4-Probe mit `--verbose` erreichte ebenfalls **40/0** und reproduzierte die ObjectDB-Warnung nicht. Sowohl im V2- als auch im V4-Verbose-Lauf meldete Godot beim Beenden die zwei StringNames `L3_DIR` und `L3_NB`; diese Bezeichner stehen im gemeinsamen Terrainshader. Ein V4-spezifischer Besitzer des einmaligen ObjectDB-Restes ist daher nicht nachgewiesen und kein Fix behauptet. Logs `%TEMP%/sb_v4_route_verbose.log` und `%TEMP%/sb_v2_route_verbose.log`.

## Gebundener Active-Capture als Vorstufe
Der unveränderte echte V4-Flug bis zur Landung lieferte beim bisherigen Capture zunächst `checkpoint_missing` (**34/1**), weil dieser ausschließlich Introduction las. Nach Auswahl des festen Heimatpfads über den realen Flow-/SimulationRoot-Owner, Stabilitätsprüfung des Heimat-Hash und Prüfung des zum Systemfingerprint passenden V4-Flottenformats: V4 **36/0**, Introduction-Home-/Active-/Loss-Sentinels bytegleich; V2-Gegenlauf **35/0**. Beide Prüfungen enden nach dem Capture und enthalten kein Active-Schreiben oder -Restore. Ein weiterer Lauf erreichte den Capture, scheiterte danach bei der separaten Boarding-Prüfung mit `pilot_not_at_ship`; der Fahrer hatte visuelle statt autoritativer Hexpositionen abgewartet. Die ursprüngliche Wegeprobe erreichte zuvor 40/0. Das sporadische Rückboarding ist damit offen und kein Teil des Capture-Nachweises. Logs `%TEMP%/sb_active_capture_red.log`, `sb_active_final_v4.log` und `sb_active_final_v2.log`; UID-Fallbacks wie oben. Vorläufiger Scope-Owner-Test **13/0**, rote Vorprobe **10/1**. Keine Menüfreigabe.

## Private Wiederherstellung der strategischen Welt
Ein real aufgenommener V4-Einsatz scheiterte zuerst mit `active_home_mismatch`, weil der Welt-Pruefer den Introduction-Slot verwendete (**36/1**). Mit derselben authentisierten Heimatbindung wie der Capture und der zum Scope passenden Flottenversion bereitet er einen privaten SimulationRoot-Kandidaten vor. Echtflug, Capture und V4-Weltkandidat bestehen **39/0**, inklusive Ablehnung fremder Heimat- und Flottenfingerprints und bytegleicher Introduction-Sentinels. Die entsprechende V2-Probe besteht **36/0**. Die aufgenommene Fixture bleibt ausschließlich im isolierten Testprofil. Logs `%TEMP%/sb_active_world_red.log`, `sb_active_world_v4.log` und `sb_active_world_v2.log`. Dies publiziert keine Welt und beweist weder Scene-Commit noch Active-Datei oder Continue.

## Gemeinsame Szenen-/Weltvorbereitung
Die neue Missionsszene reproduzierte zunächst `invalid_checkpoint_json`, weil ihr Prüfer den absichtlich ungültigen Introduction-Sentinel las (**40/1**). Der Prüfer liest nun den authentisierten Home-Scope und kontrolliert dessen Hash bei Vorbereitung und Validierung; der Welttransaktionsbesitzer reicht dafür den tatsächlichen Runtimeadapter weiter. V4-Echtflug mit privater Welt, neuer Szene und gemeinsamer Validierung **44/0** bei bytegleichen Introduction-Sentinels. V2-Gegenlauf **41/0**; Logs `%TEMP%/sb_active_scene_red.log`, `sb_active_joined_v4.log` und `sb_active_joined_v2.log`, jeweils isolierte Profile und die bekannten UID-Fallbacks. Es wurde noch kein Szene-/Weltzustand veröffentlicht und keine Active-Datei geschrieben.
