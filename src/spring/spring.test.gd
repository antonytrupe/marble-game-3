class_name SpringCoverageTest
extends GdUnitTestSuite


func test_get_data_and_load_pre_ready_round_trip_transform() -> void:
	var spring: Spring = auto_free(Spring.new())
	spring.name = "TestSpring"
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	spring.transform = expected_transform

	var data: Dictionary = spring.get_data()
	assert_str(data.name).is_equal("TestSpring")
	assert_str(data.parent).is_empty()
	assert_str(data.transform).is_equal(var_to_str(expected_transform))

	spring.load_pre_ready({"transform": var_to_str(Transform3D.IDENTITY)})
	assert_that(spring.transform).is_equal(Transform3D.IDENTITY)
	spring.load_pre_ready({})
	spring.load_post_ready({})
	assert_that(spring.transform).is_equal(Transform3D.IDENTITY)


func test_add_path_point_converts_global_position_and_sets_tilt() -> void:
	var game_root: Node = auto_free(Node.new())
	game_root.name = "Game"
	get_tree().root.add_child(game_root)
	var world: World = auto_free(mock(World))
	world.name = "World"
	for child_name: String in ["Characters", "Flora", "Fauna", "Terra", "WarpMonuments", "Items"]:
		var child: Node3D = Node3D.new()
		child.name = child_name
		world.add_child(child)
		child.owner = world
		if child_name != "Items":
			child.unique_name_in_owner = true
	game_root.add_child(world)
	var spring: Spring = auto_free(Spring.SCENE.instantiate())
	spring.position = Vector3(1.0, 2.0, 3.0)
	add_child(spring)
	var curve: Curve3D = Curve3D.new()

	spring.add_path_point(curve, Vector3(5.0, 7.0, 9.0), Vector3.UP)

	assert_int(curve.point_count).is_equal(1)
	assert_that(curve.get_point_position(0)).is_equal(Vector3(4.0, 5.0, 6.0))
	assert_float(curve.get_point_tilt(0)).is_equal_approx(0.0, 0.0001)


func test_generate_path_returns_when_path_node_is_unavailable() -> void:
	var spring: Spring = auto_free(Spring.new())

	spring.generate_downhill_path(Vector3.ZERO)

	assert_that(spring.get("path_3d")).is_null()


func test_find_lowest_neighbor_returns_origin_when_rays_miss() -> void:
	var spring: Spring = _create_spring_with_test_world()
	await get_tree().physics_frame

	var origin: Vector3 = Vector3(0.0, 5.0, 0.0)
	var result: Dictionary = spring.find_lowest_neighbor(origin)

	assert_that(result.position).is_equal(origin)
	assert_that(result.normal).is_equal(Vector3.UP)


func test_find_lowest_neighbor_and_generate_path_follow_lower_ground() -> void:
	var spring: Spring = _create_spring_with_test_world()
	var world: World = get_tree().root.get_node("Game/World") as World
	var ground: StaticBody3D = StaticBody3D.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(100.0, 0.2, 100.0)
	collision.shape = shape
	ground.add_child(collision)
	ground.position.y = -0.1
	world.terra.add_child(ground)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var result: Dictionary = spring.find_lowest_neighbor(Vector3(0.0, 5.0, 0.0))
	assert_float(result.position.y).is_equal_approx(0.0, 0.001)
	assert_that(result.normal).is_equal(Vector3.UP)

	spring.max_points = 5
	spring.generate_downhill_path(Vector3(0.0, 5.0, 0.0))
	assert_int(spring.path_3d.curve.point_count).is_equal(2)


func test_generate_path_respects_maximum_points_on_a_slope() -> void:
	var spring: Spring = _create_spring_with_test_world()
	var world: World = get_tree().root.get_node("Game/World") as World
	var ground: StaticBody3D = StaticBody3D.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(100.0, 0.2, 100.0)
	collision.shape = shape
	ground.add_child(collision)
	ground.position.y = -0.1
	ground.rotation.z = 0.1
	world.terra.add_child(ground)
	await get_tree().physics_frame
	await get_tree().physics_frame

	spring.max_points = 3
	spring.generate_downhill_path(Vector3(0.0, 5.0, 0.0))

	assert_int(spring.path_3d.curve.point_count).is_equal(4)


func _create_spring_with_test_world() -> Spring:
	var game_root: Node = auto_free(Node.new())
	game_root.name = "Game"
	get_tree().root.add_child(game_root)
	var world: World = mock(World)
	world.name = "World"
	for child_name: String in ["Characters", "Flora", "Fauna", "Terra", "WarpMonuments", "Items"]:
		var child: Node3D = Node3D.new()
		child.name = child_name
		world.add_child(child)
		child.owner = world
		if child_name != "Items":
			child.unique_name_in_owner = true
	game_root.add_child(world)
	var spring: Spring = Spring.SCENE.instantiate()
	add_child(spring)
	return spring