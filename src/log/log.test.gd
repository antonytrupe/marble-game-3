class_name MarbleLogTest
extends GdUnitTestSuite

const LOG_SCENE: PackedScene = preload("res://src/log/log.tscn")


func test_get_object_verbs_returns_requested_verbs_only() -> void:
	var instance: MarbleLog = auto_free(MarbleLog.new())
	var verbs: Array[Callable] = instance.get_object_verbs(["saw", "pick_up"])
	var methods: Array = verbs.map(func(verb: Callable) -> String: return verb.get_method())

	assert_that(methods).is_equal(["saw", "pick_up"])
	assert_that(instance.get_object_verbs(["other"])).is_empty()


func test_pick_up_returns_the_log() -> void:
	var instance: MarbleLog = auto_free(MarbleLog.new())

	assert_that(instance.pick_up(MarbleCharacter.INTERACT.RIGHT, [])).is_equal([instance])


func test_get_data_includes_log_state() -> void:
	var instance: MarbleLog = auto_free(MarbleLog.new())
	instance.name = "TestLog"
	instance.transform = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	instance.log_scale = 0.35

	var data: Dictionary = instance.get_data()
	assert_str(data.name).is_equal("TestLog")
	assert_str(data.parent).is_empty()
	assert_str(data.transform).is_equal(var_to_str(instance.transform))
	assert_float(data.log_scale).is_equal_approx(0.35, 0.0001)


func test_load_pre_ready_restores_transform_and_log_scale() -> void:
	var instance: MarbleLog = auto_free(MarbleLog.new())
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	instance.load_pre_ready({"transform": var_to_str(expected_transform), "log_scale": 0.35})

	assert_that(instance.transform).is_equal(expected_transform)
	assert_float(instance.log_scale).is_equal_approx(0.35, 0.0001)


func test_load_pre_ready_leaves_missing_fields_unchanged() -> void:
	var instance: MarbleLog = auto_free(MarbleLog.new())
	var existing_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(4.0, 5.0, 6.0))
	instance.transform = existing_transform
	instance.log_scale = 0.6
	instance.load_pre_ready({})

	assert_that(instance.transform).is_equal(existing_transform)
	assert_float(instance.log_scale).is_equal_approx(0.6, 0.0001)


func test_scene_has_persistence_group_and_capsule_collision() -> void:
	var instance: MarbleLog = auto_free(LOG_SCENE.instantiate())
	var collision: CollisionShape3D = instance.get_node("CollisionShape3D") as CollisionShape3D

	assert_bool(instance.is_in_group("persist")).is_true()
	assert_bool(collision.shape is CapsuleShape3D).is_true()
	assert_float((collision.shape as CapsuleShape3D).radius).is_equal(1.0)
	assert_float((collision.shape as CapsuleShape3D).height).is_equal(9.0)