# GdUnit generated TestSuite
class_name FactionTest
extends GdUnitTestSuite

const RED: String = "Crimson Covenant"
const BLUE: String = "Azure Alliance"
const GREEN: String = "Emerald Dominion"

var faction: Faction

func before_test() -> void:
	faction = auto_free(Faction.new())
	Faction.clear_cache()


func test_missing_relation_is_neutral() -> void:
	assert_float(faction.get_relation(RED)).is_equal(0.0)


func test_set_relation_stores_value() -> void:
	faction.set_relation(RED, 0.5)
	assert_float(faction.get_relation(RED)).is_equal(0.5)


func test_set_relation_clamps_value() -> void:
	faction.set_relation(RED, 2.0)
	assert_float(faction.get_relation(RED)).is_equal(1.0)
	faction.set_relation(RED, -2.0)
	assert_float(faction.get_relation(RED)).is_equal(-1.0)


func test_set_relation_overwrites_previous_value() -> void:
	faction.set_relation(BLUE, 0.3)
	faction.set_relation(BLUE, -0.7)
	assert_float(faction.get_relation(BLUE)).is_equal(-0.7)


func test_main_faction_returns_unaligned_without_relations() -> void:
	assert_that(faction.get_main_faction()).is_equal(FactionStatic.UNALIGNED)


func test_main_faction_returns_highest_relation() -> void:
	faction.set_relation(RED, 0.5)
	faction.set_relation(BLUE, 0.9)
	faction.set_relation(GREEN, 0.3)
	assert_that(faction.get_main_faction()).is_equal(BLUE)
	assert_that(faction.get_primary_faction()).is_equal(BLUE)


func test_main_faction_works_with_all_negative_relations() -> void:
	faction.set_relation(RED, -0.5)
	faction.set_relation(BLUE, -0.2)
	faction.set_relation(GREEN, -0.8)
	assert_that(faction.get_main_faction()).is_equal(BLUE)


func test_main_faction_ignores_unaligned_relation() -> void:
	faction.set_relation(FactionStatic.UNALIGNED, 1.0)
	faction.set_relation(RED, 0.2)
	assert_that(faction.get_main_faction()).is_equal(RED)


func test_init_default_relations_unaligned_is_neutral() -> void:
	faction._init_default_relations(FactionStatic.UNALIGNED)
	for faction_name: String in FactionStatic.NAMES:
		assert_float(faction.get_relation(faction_name)).is_equal(0.0)


func test_init_default_relations_own_faction_is_friendly() -> void:
	faction._init_default_relations(RED)
	assert_float(faction.get_relation(RED)).is_greater_equal(0.8)
	assert_float(faction.get_relation(FactionStatic.UNALIGNED)).is_equal(0.0)


func test_init_default_relations_other_factions_are_in_range() -> void:
	faction._init_default_relations(RED)
	for faction_name: String in FactionStatic.NAMES:
		if faction_name == RED or faction_name == FactionStatic.UNALIGNED:
			continue
		var value: float = faction.get_relation(faction_name)
		assert_float(value).is_greater_equal(-1.0)
		assert_float(value).is_less_equal(0.8)


func test_init_default_relations_clears_previous_values() -> void:
	faction.set_relation(RED, 1.0)
	faction._init_default_relations(BLUE)
	assert_float(faction.get_relation(BLUE)).is_greater_equal(0.8)


func test_overall_relation_identical_factions_is_positive() -> void:
	var other: Faction = auto_free(Faction.new())
	faction.set_relation(RED, 1.0)
	other.set_relation(RED, 1.0)
	assert_float(faction.get_overall_relation(other)).is_equal(1.0)


func test_overall_relation_opposite_factions_is_negative() -> void:
	var other: Faction = auto_free(Faction.new())
	for faction_name: String in FactionStatic.NAMES:
		if faction_name == FactionStatic.UNALIGNED:
			continue
		faction.set_relation(faction_name, 1.0)
		other.set_relation(faction_name, -1.0)
	assert_float(faction.get_overall_relation(other)).is_less(0.0)


func test_overall_relation_is_symmetric() -> void:
	var other: Faction = auto_free(Faction.new())
	faction.set_relation(RED, 0.8)
	faction.set_relation(BLUE, -0.3)
	other.set_relation(RED, -0.2)
	other.set_relation(GREEN, 0.6)
	var ab: float = faction.get_overall_relation(other)
	var ba: float = other.get_overall_relation(faction)
	assert_float(ab).is_equal(ba)


func test_overall_relation_with_no_shared_relations_is_zero() -> void:
	var other: Faction = auto_free(Faction.new())
	assert_float(faction.get_overall_relation(other)).is_equal(0.0)


func test_invalidate_cache_is_selective() -> void:
	var first: Faction = auto_free(Faction.new())
	var second: Faction = auto_free(Faction.new())
	var third: Faction = auto_free(Faction.new())

	first.get_overall_relation(second)
	second.get_overall_relation(third)
	assert_int(Faction._relation_cache.size()).is_equal(2)

	first.set_relation(RED, 0.5)
	assert_int(Faction._relation_cache.size()).is_equal(1)
	assert_bool(Faction._relation_cache.has(second.get_instance_id(), third.get_instance_id())).is_true()
	assert_bool(Faction._relation_cache.has(first.get_instance_id(), second.get_instance_id())).is_false()


func test_cache_entries_are_removed_when_faction_is_freed() -> void:
	var first: Faction = Faction.new()
	var second: Faction = Faction.new()
	var third: Faction = Faction.new()
	first.get_overall_relation(second)
	second.get_overall_relation(third)
	var first_id: int = first.get_instance_id()
	var second_id: int = second.get_instance_id()
	var third_id: int = third.get_instance_id()

	first.free()

	assert_bool(Faction._relation_cache.has(first_id, second_id)).is_false()
	assert_bool(Faction._relation_cache.has(second_id, third_id)).is_true()
	assert_int(Faction._relation_cache.size()).is_equal(1)
	second.free()
	third.free()
