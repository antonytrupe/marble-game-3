class_name FactionRelationTest
extends GdUnitTestSuite


func test_relation_defaults_to_neutral() -> void:
	var relation: FactionRelation = FactionRelation.new()
	assert_float(relation.value).is_equal(0.0)
	assert_that(relation.type).is_equal(FactionStatic.Type.INDIVIDUAL)
	assert_that(relation.other_type).is_equal(FactionStatic.OtherType.HATRED_KINSHIP)


func test_numeric_constructor_clamps_relation_value() -> void:
	var relation: FactionRelation = FactionRelation.new(2.0)
	assert_float(relation.value).is_equal(1.0)
	relation.value = -2.0
	assert_float(relation.value).is_equal(-1.0)


func test_constructor_sets_relation_categories_and_value() -> void:
	var relation: FactionRelation = FactionRelation.new(
		FactionStatic.Type.RACE,
		FactionStatic.OtherType.PARANOIA_TRUST,
		0.4
	)
	assert_that(relation.type).is_equal(FactionStatic.Type.RACE)
	assert_that(relation.other_type).is_equal(FactionStatic.OtherType.PARANOIA_TRUST)
	assert_float(relation.value).is_equal(0.4)