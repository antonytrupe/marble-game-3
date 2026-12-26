class_name CantTest
extends GdUnitTestSuite


func test_cant_is_sawable_and_pick_upable_when_subject_supports_them() -> void:
	var cant: Cant = auto_free(Cant.new())
	assert_int(cant.get_object_verbs([Action.Verb.SAW]).size()).is_equal(1)
	assert_int(cant.get_object_verbs([Action.Verb.PICK_UP]).size()).is_equal(1)
	assert_that(cant.get_object_verbs([Action.Verb.CHOP])).is_empty()
	var result: Dictionary = cant.pick_up(MarbleCharacter.INTERACT.RIGHT, [])
	assert_bool(result["success"]).is_true()
	assert_that(result["objects"]).is_equal([cant])


func test_load_pre_ready_restores_transform() -> void:
	var cant: Cant = auto_free(Cant.new())
	var expected: Transform3D = Transform3D(Basis.IDENTITY, Vector3(2.0, 1.0, -3.0))
	cant.load_pre_ready({"transform": var_to_str(expected)})

	assert_that(cant.transform).is_equal(expected)


func test_get_data_serializes_name_and_transform() -> void:
	var cant: Cant = auto_free(Cant.new())
	cant.name = "TestCant"
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	cant.transform = expected_transform

	var data: Dictionary = cant.get_data()
	assert_str(data.name).is_equal("TestCant")
	assert_str(data.transform).is_equal(var_to_str(expected_transform))