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


func test_process_advances_age_by_warp_speed() -> void:
	var stone: Stone = auto_free(Stone.new())
	stone.age = 10.0
	stone.warp_speed = 4

	stone._process(0.5)

	assert_float(stone.age).is_equal(12.0)


func test_get_actions_depends_on_parent_context() -> void:
	var terra: Node3D = auto_free(Node3D.new())
	terra.name = "Terra"
	var ground_stone: Stone = Stone.new()
	terra.add_child(ground_stone)
	assert_that(ground_stone.get_actions()).is_equal(["pick_up"])


func test_scene_has_persistence_group_and_sphere_collision() -> void:
	var stone_scene: PackedScene = load("res://src/stone/stone.tscn") as PackedScene
	var stone: Stone = auto_free(stone_scene.instantiate())
	var collision: CollisionShape3D = stone.get_node("CollisionShape3D") as CollisionShape3D

	assert_bool(stone.is_in_group("persist")).is_true()
	assert_bool(collision.shape is SphereShape3D).is_true()
	assert_float((collision.shape as SphereShape3D).radius).is_equal_approx(0.1, 0.0001)