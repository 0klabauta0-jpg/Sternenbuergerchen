extends RefCounted
## Schnittstelle Editor E2/E3 (28.11.2026): welche Eigenschaften ein gesetztes Objekt im Eigenschaftsfeld rechts zeigt.
## E2 (Bestücken) füllt die Schemas und das Lesen/Schreiben im VORHANDENEN Karten-/Szenarioformat.
## E3 (Oberfläche) baut das Eigenschaftsfeld und ruft nur diese drei Funktionen auf; Drehung und Höhe
## behandelt E3 selbst wie bisher.
##
## Ein Schema-Feld ist ein Dictionary:
##   {"key": String, "label": String (deutsch, echte Umlaute), "kind": "enum"|"int"|"float"|"text"|"bool",
##    "options": Array (nur bei enum: [{"value": Variant, "label": String}]), "default": Variant,
##    "min": float, "max": float (freiwillig, bei int/float)}
## Leeres Array = das Objekt hat keine Zusatz-Eigenschaften.


static func get_schema(_type_id: String) -> Array:
	return []


static func read_values(_tile: Object) -> Dictionary:
	return {}


## Gibt true zurück, wenn der Wert gültig war und geschrieben wurde.
static func write_value(_tile: Object, _key: String, _value: Variant) -> bool:
	return false
