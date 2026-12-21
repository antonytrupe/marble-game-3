class_name StumpTest
extends GdUnitTestSuite


func test_ready_clamps_scale_to_supported_range() -> void:
	var large_stump: Stump = auto_free(Stump.scene.instantiate())
	large_stump.load_pre_ready({"stump_scale": 2.0})
	add_child(large_stump)
	assert_that(large_stump.scale).is_equal(Vector3.ONE)

	var small_stump: Stump = auto_free(Stump.scene.instantiate())
	small_stump.load_pre_ready({"stump_scale": 0.0})
	add_child(small_stump)
	assert_that(small_stump.scale).is_equal(Vector3.ONE * 0.01)


func test_load_pre_ready_restores_scale_and_transform() -> void:
	var stump: Stump = auto_free(Stump.new())
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	stump.load_pre_ready({"stump_scale": 0.4, "transform": var_to_str(expected_transform)})

	assert_float(stump.stump_scale).is_equal(0.4)
	assert_that(stump.transform).is_equal(expected_transform)