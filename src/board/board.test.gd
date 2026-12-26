class_name BoardTest
extends GdUnitTestSuite


func test_pick_up_is_available_only_for_pick_up_subjects() -> void:
	var board: Board = auto_free(Board.new())
	assert_int(board.get_object_verbs([Action.Verb.PICK_UP]).size()).is_equal(1)
	assert_that(board.get_object_verbs([Action.Verb.CHOP])).is_empty()
	var result: Dictionary = board.pick_up(MarbleCharacter.INTERACT.RIGHT, [])
	assert_bool(result["success"]).is_true()
	assert_that(result["objects"]).is_equal([board])


func test_load_pre_ready_restores_transform() -> void:
	var board: Board = auto_free(Board.new())
	var expected: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	board.load_pre_ready({"transform": var_to_str(expected)})

	assert_that(board.transform).is_equal(expected)