class_name StoneTest
extends GdUnitTestSuite


func test_load_post_ready_restores_saved_stone_properties() -> void:
	var stone: Stone = auto_free(Stone.new())
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(3.0, 4.0, 5.0))
	stone.load_post_ready({
		"transform": var_to_str(expected_transform),
		"age": 123.5,
		"warp_speed": 4,
		"hardness": 80.0,
		"sharpness": 0.75,
		"brittleness": 35.0
	})

	assert_that(stone.transform).is_equal(expected_transform)
	assert_float(stone.age).is_equal(123.5)
	assert_int(stone.warp_speed).is_equal(4)
	assert_float(stone.hardness).is_equal(80.0)
	assert_float(stone.sharpness).is_equal(0.75)
	assert_float(stone.brittleness).is_equal(35.0)


func test_save_node_includes_crafting_properties() -> void:
	var stone: Stone = auto_free(Stone.new())
	stone.age = 100.0
	stone.warp_speed = 3
	stone.hardness = 75.0
	stone.sharpness = 0.25
	stone.brittleness = 60.0

	var data: Dictionary = stone.save_node()
	assert_float(data.age).is_equal(100.0)
	assert_int(data.warp_speed).is_equal(3)
	assert_float(data.hardness).is_equal(75.0)
	assert_float(data.sharpness).is_equal(0.25)
	assert_float(data.brittleness).is_equal(60.0)