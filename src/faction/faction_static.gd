class_name FactionStatic
extends RefCounted

enum Type {INDIVIDUAL, ORGANIZATION, RACE, ALIGNMENT, OTHER}

enum OtherType {HATRED_KINSHIP, PARANOIA_TRUST, MALICE_EMPATHY}

const UNALIGNED: String = "Unaligned"

const NAMES: Array[String] = [
	"Unaligned",
	"Crimson Covenant",
	"Azure Alliance",
	"Emerald Dominion",
	"Golden Order",
	"Purple Pact",
]

const COLORS: Dictionary[String, Color] = {
	"Unaligned": Color(0.7, 0.7, 0.7, 1),
	"Crimson Covenant": Color(0.8, 0.1, 0.1, 1),
	"Azure Alliance": Color(0.1, 0.2, 0.8, 1),
	"Emerald Dominion": Color(0.1, 0.6, 0.15, 1),
	"Golden Order": Color(0.9, 0.8, 0.1, 1),
	"Purple Pact": Color(0.5, 0.1, 0.7, 1),
}


static func get_faction_name(faction: Variant) -> String:
	if faction == null:
		return UNALIGNED
	var faction_name: String = str(faction)
	if faction_name.is_empty() or faction_name == UNALIGNED:
		return UNALIGNED
	return faction_name


static func get_faction_color(faction: Variant) -> Color:
	var name_str: String = str(faction)
	return COLORS.get(name_str, COLORS[UNALIGNED])


static func from_color(color: Color) -> String:
	var best_faction: String = UNALIGNED
	var best_distance: float = INF
	for faction_name: String in COLORS:
		if faction_name == UNALIGNED:
			continue
		var dist: float = _color_distance(color, COLORS[faction_name])
		if dist < best_distance:
			best_distance = dist
			best_faction = faction_name
	return best_faction


static func _color_distance(a: Color, b: Color) -> float:
	var dr: float = a.r - b.r
	var dg: float = a.g - b.g
	var db: float = a.b - b.b
	return dr * dr + dg * dg + db * db
