class_name StumpTest
extends GdUnitTestSuite


func test_ready_clamps_scale_to_supported_range() -> void:
	var large_stump: Stump = auto_free(Stump.SCENE.instantiate())
	large_stump.load_pre_ready({"stump_scale": 2.0})
	add_child(large_stump)
	assert_that(large_stump.scale).is_equal(Vector3.ONE)

	var small_stump: Stump = auto_free(Stump.SCENE.instantiate())
	small_stump.load_pre_ready({"stump_scale": 0.0})
	add_child(small_stump)
	assert_that(small_stump.scale).is_equal(Vector3.ONE * 0.01)


func test_load_pre_ready_restores_scale_and_transform() -> void:
	var stump: Stump = auto_free(Stump.new())
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	stump.load_pre_ready({"stump_scale": 0.4, "transform": var_to_str(expected_transform)})

	assert_float(stump.stump_scale).is_equal(0.4)
	assert_that(stump.transform).is_equal(expected_transform)


func test_get_data_serializes_name_parent_transform_and_scale() -> void:
	var stump: Stump = auto_free(Stump.SCENE.instantiate())
	add_child(stump)
	stump.name = "SavedStump"
	stump.stump_scale = 0.4
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	stump.transform = expected_transform

	var data: Dictionary = stump.get_data()
	assert_str(data.name).is_equal("SavedStump")
	assert_str(data.transform).is_equal(var_to_str(expected_transform))
	assert_float(data.stump_scale).is_equal(0.4)
	assert_str(data.parent).is_equal(str(get_path()))