class_name Faction extends Node

## Global cache of overall-relation results between Faction pairs.
static var _relation_cache: DualKeyCache = DualKeyCache.new()

## Cached result of get_main_faction(). Invalidated when relations change.
var _main_faction_cache: String = FactionStatic.UNALIGNED
var _main_faction_dirty: bool = true

var _from_factions: Dictionary = {}

## Relation toward each faction.
## Missing entries default to neutral (0.0).
var _relations: Dictionary[String, FactionRelation] = {}:
	set(value):
		_relations = value
		_main_faction_dirty = true
		_invalidate_cache()


func _ready() -> void:
	pass


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_relation_cache.invalidate_by_single_piece(get_instance_id())


func _init(faction: String = FactionStatic.UNALIGNED, initial_value: float = 0.0) -> void:
	if faction != FactionStatic.UNALIGNED and not faction.is_empty():
		_relations[faction] = FactionRelation.new(clampf(initial_value, -1.0, 1.0))
	_invalidate_cache()


func set_from_factions(factions: Dictionary) -> void:
	_from_factions = factions


## Returns the faction name with the highest relation value, excluding UNALIGNED.
## Returns UNALIGNED if no relations exist or all are toward UNALIGNED.
## Result is cached and invalidated when relations change.
func get_main_faction() -> String:
	if not _main_faction_dirty:
		return _main_faction_cache
	var best_faction: String = FactionStatic.UNALIGNED
	var best_value: float = -INF
	for f: String in _relations:
		if f == FactionStatic.UNALIGNED:
			continue
		if _relations[f].value > best_value:
			best_value = _relations[f].value
			best_faction = f
	_main_faction_cache = best_faction
	_main_faction_dirty = false
	return best_faction


func get_primary_faction() -> String:
	return get_main_faction()


## Returns the relation value toward the given faction name.
## Positive = friendly, negative = hostile, 0 = neutral.
func get_relation(faction: String) -> float:
	if faction in _relations:
		return _relations[faction].value
	return 0.0


## Returns an overall relation score toward another character by averaging
## the difference across all faction relations both characters share.
## Positive = similar allegiances (attract), negative = opposing (repel).
## Results are cached globally and invalidated when either faction's relations change or it is freed.
func get_overall_relation(other: Faction) -> float:
	var _start_time: int = Time.get_ticks_usec()
	var my_id: int = get_instance_id()
	var other_id: int = other.get_instance_id()
	if _relation_cache.has(my_id, other_id):
		return _relation_cache.get_value(my_id, other_id)

	var total: float = 0.0
	var count: int = 0
	for f: String in FactionStatic.NAMES:
		if f == FactionStatic.UNALIGNED:
			continue
		var my_val: float = get_relation(f)
		var other_val: float = other.get_relation(f)
		if my_val <= 0.0 and other_val <= 0.0:
			continue
		# Dot-product style: same sign = agreement, opposite = disagreement
		var product: float = my_val * other_val
		var s: float = sign(product) if product != 0 else sign(my_val + other_val)
		total += s * (abs(my_val) + abs(other_val)) / 2
		count += 1

	var result: float = 0.0 if count == 0 else total / count

	_relation_cache.insert(my_id, other_id, result)
	return result


## Sets the relation value toward the given faction name, clamped to [-1, 1].
func set_relation(other_faction: String, value: float) -> void:
	_relations[other_faction] = FactionRelation.new(clampf(value, -1.0, 1.0))
	_invalidate_cache()


## Initializes default relations based on the character's own faction.
## Same faction = 1.0 (fully friendly), other factions = -0.5 (moderately hostile).
## UNALIGNED faction gets all-neutral relations.
func _init_default_relations(my_faction: String) -> void:
	_relations.clear()
	_invalidate_cache()
	for f: String in FactionStatic.NAMES:
		if my_faction == FactionStatic.UNALIGNED or my_faction.is_empty():
			_relations[f] = FactionRelation.new(0.0)
		elif f == my_faction:
			_relations[f] = FactionRelation.new(randf_range(0.8, 1.0))
		elif f == FactionStatic.UNALIGNED:
			_relations[f] = FactionRelation.new(0.0)
		else:
			_relations[f] = FactionRelation.new(randf_range(-0.8, -0.2))


func _invalidate_cache() -> void:
	_main_faction_dirty = true
	_relation_cache.invalidate_by_single_piece(get_instance_id())


## Clears the entire relation cache. Call when bulk changes occur.
static func clear_cache() -> void:
	_relation_cache.clear()
