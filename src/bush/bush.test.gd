class_name MarbleBushTest
extends GdUnitTestSuite


func create_bush_with_berry_meshes() -> MarbleBush:
	var bush: MarbleBush = auto_free(MarbleBush.new())
	var berry_meshes: Array = []
	for _i: int in range(9):
		berry_meshes.append(auto_free(MeshInstance3D.new()))
	bush.b = berry_meshes
	return bush


func test_pick_berry_decrements_count_and_returns_one_berry() -> void:
	var bush: MarbleBush = create_bush_with_berry_meshes()
	var result: Dictionary = bush.pick_berry()

	assert_int(bush.berries).is_equal(8)
	assert_dict(result).contains_key_value("berry", {"quantity": 1})
	assert_bool(bush.b[8].visible).is_false()


func test_pick_berry_returns_empty_when_bush_is_depleted() -> void:
	var bush: MarbleBush = create_bush_with_berry_meshes()
	bush.berries = 0

	assert_that(bush.pick_berry()).is_empty()
	assert_int(bush.berries).is_equal(0)