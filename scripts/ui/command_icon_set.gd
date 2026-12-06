class_name CommandIconSet
extends RefCounted
## Gerenderte Icons der Befehlsleiste und Sternkarte (Befehlsleiste Teil 3, 06.12.2026): Tripo-Silhouetten, ein Material,
## ein Licht, Akzent je Gruppe, Kontur in Petrol. PNG 128 px unter Assets/curated/ui_icons_render/, jede mit .import in git.
## Anders als die Strichzeichen (UiShellIcons) tragen sie ihre Farbe selbst: im Spiel modulate WEISS, gesperrt TEXT_DISABLED.
## Herstellung: tools/icon_satz_rendern_blender.py, tools/icon_satz_bogen.py.

const DIR: String = "res://Assets/curated/ui_icons_render/"
const COMMAND_IDS: Array[String] = ["bewegen", "halten", "flanke", "nehmen", "angreifen", "go", "ziel", "leeren", "loeschen", "ordnen"]
## Sternkarte und Kopfzeile. Auge, Karte, Reichweite, Trupp und Aufsitzen fehlen noch (Tripo-Auftraege nicht zugelassen).
const MAP_IDS: Array[String] = ["basis", "auftraege", "handel", "erreichbar", "credits", "kommendes", "sprit", "sturmvogel"]

static var _cache: Dictionary = {}


static func all_ids() -> Array[String]:
	var ids: Array[String] = []
	ids.append_array(COMMAND_IDS)
	ids.append_array(MAP_IDS)
	return ids


## Null, wenn die Kennung keine Datei hat. Ohne Import (Pruefkopie mit fremdem Cache) wird die PNG direkt gelesen;
## ob die .import-Datei in git liegt, prueft scripts/tests/command_icon_set_verifier.gd.
static func get_icon(id: String) -> Texture2D:
	if id.is_empty():
		return null
	if _cache.has(id):
		return _cache[id] as Texture2D
	var path: String = DIR + id + ".png"
	var texture: Texture2D = null
	if ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	elif FileAccess.file_exists(path):
		var image := Image.load_from_file(path)
		if image != null and not image.is_empty():
			texture = ImageTexture.create_from_image(image)
	if texture != null:
		_cache[id] = texture
	return texture


## Farbe des Icons: ungefaerbt, gesperrt gedaempft wie die Strichzeichen.
static func tint(disabled: bool) -> Color:
	return UiTokens.TEXT_DISABLED if disabled else Color.WHITE
