class_name MonsterTest
extends GdUnitTestSuite

const MONSTER_SCENE: PackedScene = preload("res://src/monster/monster.tscn")


func test_calculate_warp_uses_closest_monument_and_resets_without_one() -> void:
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
	do_return(0.0).on(world).get_ground_y(any_float(), any_float())
	var monster: Monster = auto_free(MONSTER_SCENE.instantiate())
	add_child(monster)
	var near_monument: WarpMonument = auto_free(WarpMonument.SCENE.instantiate())
	near_monument.add_child(near_monument.age)
	add_child(near_monument)
	var far_monument: WarpMonument = auto_free(WarpMonument.SCENE.instantiate())
	far_monument.add_child(far_monument.age)
	add_child(far_monument)
	near_monument.warp_speed = 8
	far_monument.warp_speed = 60
	near_monument.position = Vector3(2.0, 0.0, 0.0)
	far_monument.position = Vector3(10.0, 0.0, 0.0)
	monster.position = Vector3.ZERO
	monster.warp_detector.warp_monuments = {"near": near_monument, "far": far_monument}

	monster.calculate_warp()
	assert_int(monster.warp_speed).is_equal(8)

	monster.warp_detector.warp_monuments.clear()
	monster.calculate_warp()
	assert_int(monster.warp_speed).is_equal(1)


func test_process_scales_mesh_and_capsule_shape_from_age() -> void:
	var monster: Monster = auto_free(MONSTER_SCENE.instantiate())
	var age: MarbleAge = monster.get_node("MarbleAge")
	var collision: CollisionShape3D = monster.get_node("CollisionShape3D") as CollisionShape3D
	collision.shape = collision.shape.duplicate()
	monster.set("age", age)
	age.age = monster.maturity / 2.0

	monster._process(0.0)

	assert_that(monster.get_node("MeshInstance3D").scale).is_equal(Vector3.ONE * 0.5)
	var shape: CapsuleShape3D = collision.shape as CapsuleShape3D
	assert_float(shape.radius).is_equal_approx(0.125, 0.0001)
	assert_float(shape.height).is_equal_approx(0.5, 0.0001)
	assert_float(collision.position.y).is_equal_approx(0.25, 0.0001)


func test_persistence_round_trip_restores_pre_ready_and_post_ready_fields() -> void:
	var monster: Monster = auto_free(MONSTER_SCENE.instantiate())
	var age: MarbleAge = monster.get_node("MarbleAge")
	monster.set("age", age)
	monster.name = "TestMonster"
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	monster.turn = 3
	monster.warp_speed = 4
	monster.transform = expected_transform
	age.age = 15.0

	var data: Dictionary = monster.get_data()
	assert_str(data.name).is_equal("TestMonster")
	assert_float(data.age).is_equal(15.0)
	assert_str(data.transform).is_equal(var_to_str(expected_transform))

	monster.load_pre_ready({"turn": 5, "warp_speed": 6})
	monster.load_post_ready({"transform": var_to_str(Transform3D.IDENTITY), "age": 20.0})
	assert_int(monster.turn).is_equal(5)
	assert_int(monster.warp_speed).is_equal(6)
	assert_that(monster.transform).is_equal(Transform3D.IDENTITY)
	assert_float(age.age).is_equal(20.0)


func test_scene_has_fauna_persistence_and_capsule_collision() -> void:
	var monster: Monster = auto_free(MONSTER_SCENE.instantiate())
	var collision: CollisionShape3D = monster.get_node("CollisionShape3D") as CollisionShape3D

	assert_bool(monster.is_in_group("fauna")).is_true()
	assert_bool(monster.is_in_group("persist")).is_true()
	assert_bool(collision.shape is CapsuleShape3D).is_true()
	assert_float((collision.shape as CapsuleShape3D).radius).is_equal(0.25)
	assert_float((collision.shape as CapsuleShape3D).height).is_equal(1.0)


func test_process_clamps_scale_for_very_young_and_mature_monsters() -> void:
	var monster: Monster = auto_free(MONSTER_SCENE.instantiate())
	var age: MarbleAge = monster.get_node("MarbleAge")
	monster.set("age", age)
	var collision: CollisionShape3D = monster.get_node("CollisionShape3D") as CollisionShape3D
	collision.shape = collision.shape.duplicate()
	var shape: CapsuleShape3D = collision.shape as CapsuleShape3D

	age.age = 0.0
	monster._process(0.0)
	assert_that(monster.get_node("MeshInstance3D").scale).is_equal(Vector3.ONE * 0.1)
	assert_float(shape.radius).is_equal_approx(0.025, 0.0001)
	assert_float(shape.height).is_equal_approx(0.1, 0.0001)
	assert_float(collision.position.y).is_equal_approx(0.05, 0.0001)

	age.age = monster.maturity * 2.0
	monster._process(0.0)
	assert_that(monster.get_node("MeshInstance3D").scale).is_equal(Vector3.ONE)
	assert_float(shape.radius).is_equal_approx(0.25, 0.0001)
	assert_float(shape.height).is_equal_approx(1.0, 0.0001)
	assert_float(collision.position.y).is_equal_approx(0.5, 0.0001)