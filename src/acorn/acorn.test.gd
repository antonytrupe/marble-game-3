class_name AcornTest
extends GdUnitTestSuite


func test_acorn_supports_pick_up_and_plant_actions() -> void:
	var acorn: Acorn = auto_free(Acorn.new())
	assert_that(acorn.get_actions()).is_equal(["pick_up", "plant"])


func test_acorn_scene_has_flora_persistence_and_collision_setup() -> void:
	var acorn: Acorn = auto_free(Acorn.get_scene().instantiate())
	add_child(acorn)

	assert_bool(acorn.is_in_group("flora")).is_true()
	assert_bool(acorn.is_in_group("persist")).is_true()

	var body: RigidBody3D = acorn.get_node("RigidBody3D") as RigidBody3D
	var collision: CollisionShape3D = body.get_node("CollisionShape3D") as CollisionShape3D
	assert_bool(collision.shape is SphereShape3D).is_true()
	assert_float((collision.shape as SphereShape3D).radius).is_equal_approx(0.03, 0.0001)