class_name UtilitiesTest
extends GdUnitTestSuite


func test_random_vector_stays_within_radius_on_ground_plane() -> void:
	var center: Vector3 = Vector3(12.0, 40.0, -7.0)
	for _i: int in range(20):
		var point: Vector3 = Utilities._get_random_vector(5.0, center)
		var distance: float = Vector2(point.x - center.x, point.z - center.z).length()
		assert_float(distance).is_less_equal(5.0)
		assert_float(point.y).is_equal(0.0)


func test_zero_radius_returns_center_xz_at_ground_level() -> void:
	var center: Vector3 = Vector3(3.0, 9.0, -4.0)
	assert_that(Utilities._get_random_vector(0.0, center)).is_equal(Vector3(3.0, 0.0, -4.0))