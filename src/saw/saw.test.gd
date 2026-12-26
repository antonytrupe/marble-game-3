class_name SawTest
extends GdUnitTestSuite


func test_saw_is_a_subject_verb_and_pick_up_is_a_conditional_object_verb() -> void:
	var saw: Saw = auto_free(Saw.new())
	assert_that(saw.get_subject_verbs().map(
		func(verb: Callable) -> Action.Verb: return Action.get_verb_from_method(verb.get_method())
	)).contains(Action.Verb.SAW)
	assert_int(saw.get_object_verbs([Action.Verb.PICK_UP]).size()).is_equal(1)
	assert_that(saw.get_object_verbs([Action.Verb.CHOP])).is_empty()
	var pick_up_result: Dictionary = saw.pick_up(MarbleCharacter.INTERACT.LEFT, [])
	assert_bool(pick_up_result["success"]).is_true()
	assert_that(pick_up_result["objects"]).is_equal([saw])
	var saw_result: Dictionary = saw.saw(MarbleCharacter.INTERACT.LEFT, [])
	assert_bool(saw_result["success"]).is_true()
	assert_that(saw_result["objects"]).is_empty()


func test_load_pre_ready_restores_transform() -> void:
	var saw: Saw = auto_free(Saw.new())
	var expected: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-1.0, 0.5, 4.0))
	saw.load_pre_ready({"transform": var_to_str(expected)})

	assert_that(saw.transform).is_equal(expected)