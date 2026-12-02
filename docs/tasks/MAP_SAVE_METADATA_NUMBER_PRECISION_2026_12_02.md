# Map-SaveAs: numerische Genauigkeit fremder Metadaten

## Beobachtung und Ziel
`map_save_metadata_roundtrip_verifier` meldet auf unverändertem Ausgangsstand und nach einer experimentellen Loader-Aufteilung jeweils 41/42. Bei `satellite_crash_site.place_presentation.props[75].center[1]` unterscheiden sich die von Godot erneut eingelesenen Double-Werte um ungefähr 4,4e-16. Struktur und übrige Felder bleiben erhalten. Ein sichtbarer Verlust des verwendeten Vector2 ist damit nicht belegt; der bestehende exakte Test bleibt unverändert rot.

Eine separate synthetische Godot-4.6.2-Probe zeigt, dass der JSON-Parser `9007199254740993` schon beim Einlesen auf `9007199254740992` rundet. Die untersuchten Metadaten der tatsächlichen Absturzstelle enthalten keine Integer über 2^53. Daraus folgt keine Behauptung, dass dort ein Benutzerwert dieser Größe verloren gegangen ist; beliebige unbekannte Metadaten brauchen jedoch einen ausdrücklichen numerischen Erhaltungsvertrag.

## Umfang und Nichtziele
Den tatsächlichen Editor-SaveAs-/Metadatenvertrag und relevante Fremddaten untersuchen. Erst bei einem reproduzierten fachlich relevanten Verlust einen getrennten Fix entwerfen, der unbekannte Metadaten und absichtliche Editoränderungen bewahrt. Keine pauschale Parseränderung, kein Toleranzvergleich als Ersatz für den Erhaltungsvertrag und keine Änderung bestehender Karten oder Nutzerstände.

## Abnahme und Prüfung
Beispiel mit realem Nutzerwert und sichtbarer oder vertraglich relevanter Auswirkung, exakter Vorher-/Nachher-Nachweis; SaveAs, erneut öffnen und absichtliche Metadatenbearbeitung ohne Überschreiben des Originals prüfen. Numerische Grenzen, Dezimalwerte und nicht bearbeitete Fremdmetadaten getrennt prüfen; betroffene Editorkarten und Einzelspieler-Maps bleiben kompatibel.

## Dateien und Evidenz
`scripts/terrain/terrain_map_data.gd`, `scripts/tests/map_save_metadata_roundtrip_verifier.gd`, `maps/satellite_crash_site.json`. Baseline `%TEMP%/sb_h1_meta_baseline_fc5ab973fe71462d9a148de01e29089a/baseline.log`; isolierte Parserprobe `%TEMP%/sb_h1_json_number_probe.gd`, Eigenschaftsvergleich `%TEMP%/sb_h1_place_diff_probe.gd`. Offenes Risiko: Godots JSON-Zahlenkonvertierung kann in fremden Daten größere Veränderungen bewirken; ein generischer Workaround muss auch Bearbeitbarkeit und Metadatenbesitz erhalten.
