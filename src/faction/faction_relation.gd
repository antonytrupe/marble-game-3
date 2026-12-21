class_name FactionRelation


const ATTRACT_RANGE: float = 256.0
const REPEL_RANGE: float = 32.0
const ATTRACT_STRENGTH: float = 32.0
const REPEL_STRENGTH: float = 8.0
const MOVE_SPEED: float = 1.5
const SEPARATION_DISTANCE: float = 8.0
const SEPARATION_STRENGTH: float = 4.0


class emotion:
	var value: float = 0.0
	@warning_ignore("shadowed_variable")
	func _init(value: float) -> void:
		self.value = value

## Degree of friendliness (+) or hostility (-) toward a faction.
## Values range from -1.0 (fully hostile) to 1.0 (fully allied).
#HATRED_KINSHIP
var HATRED_KINSHIP: emotion = emotion.new(0.0)
#PARANOIA_TRUST
var PARANOIA_TRUST: emotion = emotion.new(0.0)
#MALICE_EMPATHY
var MALICE_EMPATHY: emotion = emotion.new(0.0)

var type: FactionStatic.Type
var other_type: FactionStatic.OtherType

var value: float:
	get:
		return HATRED_KINSHIP.value
	set(v):
		HATRED_KINSHIP.value = clampf(v, -1.0, 1.0)


@warning_ignore("shadowed_variable")
func _init(p1: Variant = FactionStatic.Type.INDIVIDUAL,
		p2: Variant = FactionStatic.OtherType.HATRED_KINSHIP,
		p3: float = 0.0) -> void:
	if p1 is float or p1 is int:
		self.value = float(p1)
	else:
		if p1 is FactionStatic.Type:
			self.type = p1
		if p2 is FactionStatic.OtherType:
			self.other_type = p2
		self.value = p3
