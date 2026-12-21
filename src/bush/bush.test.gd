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


func test_get_actions_exposes_berry_picking() -> void:
	var bush: MarbleBush = auto_free(MarbleBush.new())

	assert_that(bush.get_actions()).is_equal(["pick_berry"])


func test_setup_shows_only_the_remaining_berries() -> void:
	var bush: MarbleBush = create_bush_with_berry_meshes()
	bush.berries = 3

	for i: int in range(3):
		assert_bool(bush.b[i].visible).is_true()
	for i: int in range(3, 9):
		assert_bool(bush.b[i].visible).is_false()

	bush.berries = 0
	for berry: MeshInstance3D in bush.b:
		assert_bool(berry.visible).is_false()


func test_scene_has_flora_persistence_and_capsule_collision() -> void:
	var bush: MarbleBush = auto_free(MarbleBush.SCENE.instantiate())
	var collision: CollisionShape3D = bush.get_node("CollisionShape3D") as CollisionShape3D

	assert_bool(bush.is_in_group("flora")).is_true()
	assert_bool(bush.is_in_group("persist")).is_true()
	assert_bool(collision.shape is CapsuleShape3D).is_true()
	assert_float((collision.shape as CapsuleShape3D).radius).is_equal(1.0)
	assert_float((collision.shape as CapsuleShape3D).height).is_equal(3.0)


func test_load_post_ready_restores_age_berries_and_warp_speed() -> void:
	var bush: MarbleBush = create_bush_with_berry_meshes()
	bush.age = MarbleAge.new()
	bush.add_child(bush.age)
	bush.load_post_ready({"age": 42.0, "berries": 4, "warp_speed": 3.0})

	assert_float(bush.age.age).is_equal(42.0)
	assert_int(bush.berries).is_equal(4)
	assert_float(bush.warp_speed).is_equal(3.0)
	for i: int in range(4):
		assert_bool(bush.b[i].visible).is_true()
	for i: int in range(4, 9):
		assert_bool(bush.b[i].visible).is_false()


func test_calculate_warp_uses_closest_monument_or_default() -> void:
	var bush: MarbleBush = auto_free(MarbleBush.new())
	var detector: WarpDetector = auto_free(WarpDetector.new())
	var near_monument: WarpMonument = auto_free(WarpMonument.new())
	var far_monument: WarpMonument = auto_free(WarpMonument.new())
	near_monument.add_child(near_monument.age)
	far_monument.add_child(far_monument.age)
	bush.warp_detector = detector
	bush.position = Vector3.ZERO
	near_monument.position = Vector3(2.0, 0.0, 0.0)
	far_monument.position = Vector3(10.0, 0.0, 0.0)
	near_monument.warp_speed = 8
	far_monument.warp_speed = 60
	detector.warp_monuments = {"near": near_monument, "far": far_monument}

	bush.calculate_warp()
	var closest_warp_speed: float = bush.warp_speed

	detector.warp_monuments.clear()
	bush.calculate_warp()

	assert_float(closest_warp_speed).is_equal(8.0)
	assert_float(bush.warp_speed).is_equal(1.0)