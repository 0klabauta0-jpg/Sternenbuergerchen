extends RefCounted
## Paket F „Kamera zum Trupp“: Welcher Trupp wird angefahren? Reine Funktion ohne Zustand.
## Vertrag: docs/tasks/PAKET_F_KAMERA_ZUM_TRUPP_2026_12_05.md
## - Ohne Trupp: kein Ziel ("").
## - Steht die Kamera noch auf dem zuletzt angefahrenen Trupp, geht es zum nächsten (am Ende wieder der erste).
## - Sonst der gewählte Trupp, ohne Auswahl der erste.


static func pick_target(available: PackedStringArray, selected: PackedStringArray, last_focused: String, camera_still_on_last: bool) -> String:
	if available.is_empty():
		return ""
	var last_index: int = available.find(last_focused)
	if camera_still_on_last and last_index >= 0 and (selected.has(last_focused) or selected.is_empty()):
		return available[(last_index + 1) % available.size()]
	for fireteam_id in selected:
		if available.has(fireteam_id):
			return fireteam_id
	return available[0]
