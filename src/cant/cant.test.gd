class_name CantTest
extends GdUnitTestSuite


func test_cant_is_sawable_and_pick_upable_when_subject_supports_them() -> void:
	var cant: Cant = auto_free(Cant.new())
	assert_int(cant.get_object_verbs(["saw"]).size()).is_equal(1)
	assert_int(cant.get_object_verbs(["pick_up"]).size()).is_equal(1)
	assert_that(cant.get_object_verbs(["chop"])).is_empty()
	assert_that(cant.pick_up(MarbleCharacter.INTERACT.RIGHT, [])).is_equal([cant])


func test_load_pre_ready_restores_transform() -> void:
	var cant: Cant = auto_free(Cant.new())
	var expected: Transform3D = Transform3D(Basis.IDENTITY, Vector3(2.0, 1.0, -3.0))
	cant.load_pre_ready({"transform": var_to_str(expected)})

	assert_that(cant.transform).is_equal(expected)