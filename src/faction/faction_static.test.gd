class_name FactionStaticTest
extends GdUnitTestSuite


func test_missing_faction_names_normalize_to_unaligned() -> void:
	assert_str(FactionStatic.get_faction_name(null)).is_equal(FactionStatic.UNALIGNED)
	assert_str(FactionStatic.get_faction_name("")).is_equal(FactionStatic.UNALIGNED)
	assert_str(FactionStatic.get_faction_name(FactionStatic.UNALIGNED)).is_equal(FactionStatic.UNALIGNED)


func test_nonempty_faction_name_is_preserved() -> void:
	assert_str(FactionStatic.get_faction_name(42)).is_equal("42")


func test_unknown_faction_color_falls_back_to_unaligned() -> void:
	assert_that(FactionStatic.get_faction_color("Unknown Faction")).is_equal(
		FactionStatic.COLORS[FactionStatic.UNALIGNED]
	)


func test_from_color_returns_closest_named_faction() -> void:
	assert_str(FactionStatic.from_color(FactionStatic.COLORS["Azure Alliance"])).is_equal("Azure Alliance")


func test_color_distance_ignores_alpha() -> void:
	assert_float(FactionStatic._color_distance(Color(0.2, 0.4, 0.6, 0.0), Color(0.2, 0.4, 0.6, 1.0))).is_equal(0.0)