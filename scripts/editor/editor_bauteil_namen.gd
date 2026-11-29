extends RefCounted
## Deutsche Anzeigenamen fuer die Bauteile der Palette (E3 S11).
## data/terrain_tile_catalog.json bleibt unveraendert (gehoert E1/E2); viele Katalognamen sind noch englisch
## ("Station Floor Panel"). Diese Hilfe uebersetzt sie wortweise nur fuer die Anzeige. Deutsche Namen (Kiste, Frachtcontainer, ...)
## und unbekannte Woerter bleiben, wie sie sind. Sobald der Katalog deutsch ist, wird die Uebersetzung wirkungslos.

const PHRASES: Dictionary = {
	"Frontier Ensemble Footprint": "Gebäude-Grundfläche",
	"Space Kit": "Raumbausatz",
	"Water/River Tile": "Fluss-Kachel",
	"Sand/Dirt": "Sand/Erde",
	"Rock/Dirt": "Fels/Erde",
}
const WORDS: Dictionary = {
	"Armrest": "Armlehne", "Arms": "Armlehnen", "Balcony": "Balkon", "Barrel": "Fass", "Barrels": "Fässer", "Barrier": "Barriere",
	"Bed": "Bett", "Big": "Groß", "Blocker": "Sperre", "Box": "Kiste", "Bush": "Busch", "Cactus": "Kaktus", "Cargo": "Fracht",
	"Center": "Mitte", "Chair": "Stuhl", "Closed": "Geschlossen", "Corner": "Ecke", "Cover": "Deckung", "Cross": "Kreuzung",
	"Crystals": "Kristalle", "Cushion": "Kissen", "Deco": "Deko", "Desk": "Schreibtisch", "Detailed": "Detailliert",
	"Dirt": "Erde", "Dish": "Schale", "Display": "Anzeige", "Door": "Tür", "Double": "Doppel", "End": "Ende", "Factory": "Fabrik",
	"Flat": "Flach", "Floor": "Boden", "Gate": "Tor", "Grass": "Gras", "Half": "Halb", "Headrest": "Kopfstütze", "High": "Hoch",
	"Inset": "Einsatz", "Kit": "Bausatz", "Large": "Groß", "Logs": "Baumstämme", "Machine": "Maschine", "Med": "Medizin",
	"Modular": "Modular", "Monorail": "Einschienenbahn", "Nature": "Natur", "Open": "Offen", "Panel": "Platte", "Patch": "Fleck",
	"Pipe": "Rohr", "Rail": "Schiene", "Raised": "Erhöht", "River": "Fluss", "Road": "Straße", "Rock": "Fels", "Rocks": "Felsen",
	"Satellite": "Satellit", "Screen": "Bildschirm", "Single": "Einzel", "Skip": "Mulde", "Small": "Klein", "Space": "Raum",
	"Speeder": "Gleiter", "Split": "Abzweigung", "Stool": "Hocker", "Straight": "Gerade", "Structure": "Struktur", "Table": "Tisch",
	"Tall": "Hoch", "Terrain": "Gelände", "Tile": "Kachel", "Train": "Zug", "Tree": "Baum", "Wall": "Wand", "Water": "Wasser",
	"Wide": "Breit",
}


static func translate(display_name: String) -> String:
	var text: String = display_name.strip_edges()
	if text.is_empty():
		return text
	for phrase in PHRASES.keys():
		text = text.replace(String(phrase), String(PHRASES[phrase]))
	var result: PackedStringArray = PackedStringArray()
	for token in text.split(" ", false):
		var word: String = String(token)
		var translated: String = String(WORDS.get(word, word))
		# Doppelte Nachbarwoerter ("Gelände Gelände Straße") zusammenfassen.
		if result.size() > 0 and result[result.size() - 1] == translated:
			continue
		result.append(translated)
	return " ".join(result)
