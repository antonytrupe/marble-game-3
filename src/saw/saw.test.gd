class_name SawTest
extends GdUnitTestSuite


func test_saw_is_a_subject_verb_and_pick_up_is_a_conditional_object_verb() -> void:
	var saw: Saw = auto_free(Saw.new())
	assert_that(saw.get_subject_verbs().map(func(verb: Callable) -> String: return verb.get_method())).contains("saw")
	assert_int(saw.get_object_verbs(["pick_up"]).size()).is_equal(1)
	assert_that(saw.get_object_verbs(["chop"])).is_empty()
	assert_that(saw.pick_up(MarbleCharacter.INTERACT.LEFT, [])).is_equal([saw])
	assert_that(saw.saw(MarbleCharacter.INTERACT.LEFT, [])).is_empty()


func test_load_pre_ready_restores_transform() -> void:
	var saw: Saw = auto_free(Saw.new())
	var expected: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-1.0, 0.5, 4.0))
	saw.load_pre_ready({"transform": var_to_str(expected)})

	assert_that(saw.transform).is_equal(expected)