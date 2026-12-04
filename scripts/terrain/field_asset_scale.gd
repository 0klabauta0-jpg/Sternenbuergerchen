extends RefCounted
## Physical scale for metre-authored models on the fixed outdoor game hex.
const LEGACY_UNITS_PER_METER := 0.2908
const FACTOR := 4.0
const UNITS_PER_METER := LEGACY_UNITS_PER_METER * FACTOR
# The base clearance map represents the same physical sizes on its own
# quarter-cell navigation frame. Coordinates and stored positions stay local.
const HOME_UNITS_PER_METER := 0.3383

## Kenney's station frame starts at .7114 source units above the threshold.
## Preserve its cell / port pitch along the deck and calibrate the up axis.
const STATION_LINTEL_SOURCE_HEIGHT := 0.7114
const STATION_DOOR_CLEARANCE_METERS := 2.10
const STATION_MODEL_SCALE := 0.90
const STATION_UP_FACTOR := (STATION_DOOR_CLEARANCE_METERS * UNITS_PER_METER) / (STATION_LINTEL_SOURCE_HEIGHT * STATION_MODEL_SCALE)

static func station_architecture(type_id: String) -> bool:
	return type_id.begins_with("station_set_wall") or type_id.begins_with("station_set_door")
