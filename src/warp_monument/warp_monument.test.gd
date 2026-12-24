class_name WarpMonumentTest
extends GdUnitTestSuite

const MONUMENT_SCENE: PackedScene = preload("res://src/warp_monument/warp_monument.tscn")


func _create_monument() -> WarpMonument:
	var monument: WarpMonument = auto_free(MONUMENT_SCENE.instantiate())
	monument.add_child(monument.age)
	add_child(monument)
	return monument


func test_process_advances_age_and_updates_clock_and_calendar() -> void:
	var monument: WarpMonument = _create_monument()
	monument.age.age = MarbleAge.SECONDS_IN_HOUR + 2 * MarbleAge.SECONDS_IN_MINUTE + 3
	monument._process(2.0)

	assert_float(monument.age.age).is_equal(float(MarbleAge.SECONDS_IN_HOUR + 2 * MarbleAge.SECONDS_IN_MINUTE + 5))
	assert_str(monument.label_3d.text).is_equal("01:02:05")
	assert_str(monument.day_of_month_label.text).is_equal("1")
	assert_str(monument.month_of_year_label.text).is_equal(MarbleAge.MONTHS[0])


func test_clock_hands_follow_warp_speed_visibility_thresholds() -> void:
	var monument: WarpMonument = _create_monument()
	monument.warp_speed = WarpMonument.VISIBILITY_THRESHOLD_SECONDS
	monument._update_clock_visuals()
	assert_bool(monument.second_hand.visible).is_true()
	assert_bool(monument.minute_hand.visible).is_true()
	assert_bool(monument.hour_hand.visible).is_true()

	monument.warp_speed = WarpMonument.VISIBILITY_THRESHOLD_SECONDS + 1
	monument._update_clock_visuals()
	assert_bool(monument.second_hand.visible).is_false()
	assert_bool(monument.minute_hand.visible).is_true()

	monument.warp_speed = WarpMonument.VISIBILITY_THRESHOLD_MINUTES + 1
	monument._update_clock_visuals()
	assert_bool(monument.minute_hand.visible).is_false()
	assert_bool(monument.hour_hand.visible).is_true()

	monument.warp_speed = WarpMonument.VISIBILITY_THRESHOLD_HOURS + 1
	monument._update_clock_visuals()
	assert_bool(monument.hour_hand.visible).is_false()


func test_radius_and_warp_updates_synchronize_scene_and_body_warp() -> void:
	var monument: WarpMonument = _create_monument()
	var monster: Monster = auto_free(Monster.new())
	var detector: WarpDetector = auto_free(WarpDetector.new())
	monster.warp_detector = detector

	monument.radius = 5
	monument.warp_speed = 8
	monument._on_scanner_body_entered(monster)

	assert_float(monument.sphere.mesh.radius).is_equal(5.0)
	assert_float(monument.sphere.mesh.height).is_equal(10.0)
	assert_float(monument.scanner_shape.shape.radius).is_equal(5.0)
	assert_int(monster.warp_speed).is_equal(8)
	assert_that(monument.bodies.get(monster.name)).is_same(monster)
	assert_that(detector.warp_monuments.get(monument.name)).is_same(monument)

	monument._on_scanner_body_exited(monster)
	assert_that(monument.bodies).is_empty()
	assert_that(detector.warp_monuments).is_empty()
	assert_int(monster.warp_speed).is_equal(1)


func test_persistence_round_trip_restores_transform_age_and_settings() -> void:
	var monument: WarpMonument = _create_monument()
	monument.name = "TestMonument"
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	monument.transform = expected_transform
	monument.age.age = 10.0
	monument.warp_speed = 4
	monument.radius = 6

	var data: Dictionary = monument.get_data()
	assert_str(data.name).is_equal("TestMonument")
	assert_str(data.transform).is_equal(var_to_str(expected_transform))
	assert_float(data.age).is_equal(10.0)

	monument.load_pre_ready({"transform": var_to_str(Transform3D.IDENTITY)})
	monument.load_post_ready({"age": 20.0, "warp_speed": 8, "radius": 9})
	assert_that(monument.transform).is_equal(Transform3D.IDENTITY)
	assert_float(monument.age.age).is_equal(20.0)
	assert_int(monument.warp_speed).is_equal(8)
	assert_int(monument.radius).is_equal(9)
	assert_float(monument.scanner_shape.shape.radius).is_equal(9.0)


func test_remote_settings_are_bounded_and_setters_clamp_values() -> void:
	var monument: WarpMonument = _create_monument()
	monument.warp_speed = 8
	monument.radius = 6
	monument.request_server_update(WarpMonument.MAX_WARP_SPEED + 1, 7)
	assert_int(monument.warp_speed).is_equal(8)
	assert_int(monument.radius).is_equal(6)

	monument.warp_speed = WarpMonument.MAX_WARP_SPEED + 1
	monument.radius = WarpMonument.MAX_RADIUS + 1
	assert_int(monument.warp_speed).is_equal(WarpMonument.MAX_WARP_SPEED)
	assert_int(monument.radius).is_equal(WarpMonument.MAX_RADIUS)