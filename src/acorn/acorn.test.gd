class_name AcornTest
extends GdUnitTestSuite


func test_acorn_supports_pick_up_and_plant_actions() -> void:
	var acorn: Acorn = auto_free(Acorn.new())
	assert_that(acorn.get_actions()).is_equal(["pick_up", "plant"])