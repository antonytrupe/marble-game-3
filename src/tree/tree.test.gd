class_name MarbleTreeTest
extends GdUnitTestSuite

const TREE_VISUAL_BATCH_SCRIPT: Script = preload("res://src/tree/tree_visual_batch.gd")

var _game: Node
var _world: World


func after_test() -> void:
	if is_instance_valid(_game):
		get_tree().root.remove_child(_game)
		_game.free()


func _create_tree() -> MarbleTree:
	_game = Node.new()
	_game.name = "Game"
	_world = World.new()
	_world.name = "World"
	for child_name: String in ["Characters", "Flora", "Fauna", "Terra", "WarpMonuments", "Items"]:
		var child: Node3D = Node3D.new()
		child.name = child_name
		_world.add_child(child)
		child.owner = _world
		if child_name != "Items":
			child.unique_name_in_owner = true
	var tree_visual_batch: Node3D = Node3D.new()
	tree_visual_batch.name = "TreeVisualBatch"
	tree_visual_batch.set_script(TREE_VISUAL_BATCH_SCRIPT)
	_world.add_child(tree_visual_batch)
	_game.add_child(_world)
	var main_menu_scene: PackedScene = load("res://src/window/window.tscn")
	var main_menu: Node = main_menu_scene.instantiate()
	main_menu.name = "MainMenu"
	_game.add_child(main_menu)
	var server_scene: PackedScene = load("res://src/server/server.tscn")
	_game.add_child(server_scene.instantiate())
	var client_scene: PackedScene = load("res://src/client/client.tscn")
	_game.add_child(client_scene.instantiate())
	get_tree().root.add_child(_game)
	var tree_scene: PackedScene = load("res://src/tree/tree.tscn")
	var tree: MarbleTree = tree_scene.instantiate()
	_world.flora.add_child(tree)
	return tree


func test_tree_size_is_configured_for_replication_instead_of_body_scale() -> void:
	var tree_scene: PackedScene = load("res://src/tree/tree.tscn")
	var tree: MarbleTree = auto_free(tree_scene.instantiate())
	var synchronizer: MultiplayerSynchronizer = tree.get_node("MultiplayerSynchronizer")

	assert_bool(synchronizer.replication_config.has_property(NodePath(".:tree_size"))).is_true()
	assert_bool(synchronizer.replication_config.has_property(NodePath(".:scale"))).is_false()


func test_chop_progress_scales_with_tree_size() -> void:
	var tree: MarbleTree = auto_free(MarbleTree.new())
	tree.tree_size = 0.5

	tree.chop(MarbleCharacter.INTERACT.RIGHT, [])
	tree.chop(MarbleCharacter.INTERACT.RIGHT, [])

	assert_float(tree.chop_progress).is_equal_approx(2.0 / 20.5, 0.0001)
	assert_int(tree.chop_stage).is_equal(1)


func test_chop_rejects_tree_that_is_already_felled() -> void:
	var tree: MarbleTree = auto_free(MarbleTree.new())
	tree.chop_progress = 1.0

	var result: Dictionary = tree.chop(MarbleCharacter.INTERACT.RIGHT, [])

	assert_bool(result["success"]).is_false()
	assert_str(result["reason"]).is_equal(Action.REASON_TREE_ALREADY_FELLED)
	assert_float(tree.chop_progress).is_equal(1.0)


func test_chopping_tree_spawns_log_with_tree_size() -> void:
	var tree: MarbleTree = _create_tree()
	tree.tree_size = 0.4
	tree.chop_progress = 0.99

	var result: Dictionary = tree.chop(MarbleCharacter.INTERACT.RIGHT, [])
	await get_tree().physics_frame
	await get_tree().physics_frame

	var log: MarbleLog
	for child: Node in _world.flora.get_children():
		if child is MarbleLog:
			log = child as MarbleLog

	assert_bool(result["success"]).is_true()
	assert_object(log).is_not_null()
	assert_float(log.log_scale).is_equal_approx(0.4, 0.0001)
	assert_float(log.scale.x).is_equal_approx(0.4, 0.0001)
	assert_float(log.scale.y).is_equal_approx(0.4, 0.0001)
	assert_float(log.scale.z).is_equal_approx(0.4, 0.0001)


func test_chop_progress_is_available_only_as_an_object_verb() -> void:
	var tree: MarbleTree = auto_free(MarbleTree.new())
	assert_int(tree.get_object_verbs([Action.Verb.CHOP]).size()).is_equal(1)
	assert_that(tree.get_object_verbs([Action.Verb.PICK_UP])).is_empty()


func test_ready_updates_tree_size_collisions_and_batched_chop_stage() -> void:
	var tree: MarbleTree = _create_tree()
	tree.age.age = tree.maturity / 2.0
	tree.update_visuals()
	tree.chop_stage = 2

	assert_that(tree.scale).is_equal(Vector3.ONE)
	assert_that(tree.tree_visuals.scale).is_equal(Vector3.ONE * 0.5)
	var trunk_shape: CylinderShape3D = tree.trunk_collision.shape as CylinderShape3D
	assert_float(trunk_shape.height).is_equal_approx(5.0, 0.0001)
	assert_float(trunk_shape.radius).is_equal_approx(0.5, 0.0001)
	assert_float(tree.trunk_collision.position.y).is_equal_approx(2.5, 0.0001)
	var warp_shape: SphereShape3D = tree.warp_detector_collision.shape as SphereShape3D
	assert_float(warp_shape.radius).is_equal_approx(0.475, 0.0001)
	assert_str(tree.label_3d.text).is_equal("Age:%.f\nWarp:%.f\nScale:%.2f" % [tree.age.age, tree.warp_speed, 0.5])
	await get_tree().process_frame
	var tree_visual_batch: Node = _world.get_node("TreeVisualBatch")
	assert_bool(tree_visual_batch.get_parent() == _world).is_true()
	assert_bool(_world.flora.get_node_or_null("TreeVisualBatch") == null).is_true()
	assert_int(tree_visual_batch.call("get_trunk_stage_instance_count", 0)).is_equal(0)
	assert_int(tree_visual_batch.call("get_trunk_stage_instance_count", 2)).is_equal(1)


func test_batched_tree_visuals_use_the_grounded_tree_transform() -> void:
	var tree: MarbleTree = _create_tree()
	tree.position = Vector3(3.0, 2.0, 4.0)
	tree.age.age = tree.maturity / 2.0
	tree.update_visuals()
	await get_tree().process_frame
	await get_tree().process_frame

	assert_float(tree.tree_visuals.global_position.y).is_equal_approx(tree.global_position.y, 0.0001)
	var tree_visual_batch: Node3D = _world.get_node("TreeVisualBatch") as Node3D
	var trunk_multimesh: MultiMesh = tree_visual_batch.get("_trunk_multimeshes")[0]
	var trunk_bounds: AABB = trunk_multimesh.custom_aabb
	var tree_low_detail: bool = tree_visual_batch.get("_tree_low_detail")[tree]
	var leaf_multimesh: MultiMesh = tree_visual_batch.get(
		"_low_detail_leaf_multimesh" if tree_low_detail else "_leaf_multimesh"
	)
	var expected_leaf_origin: Vector3 = tree_visual_batch.global_transform.affine_inverse() \
		* tree.get_leaf_global_transform(0).origin

	assert_float(trunk_bounds.position.y).is_equal_approx(tree.global_position.y, 0.0001)
	assert_bool(leaf_multimesh.custom_aabb.has_point(expected_leaf_origin)).is_true()


func test_tree_size_changes_do_not_leak_between_instances() -> void:
	var tree: MarbleTree = _create_tree()
	var tree_scene: PackedScene = load("res://src/tree/tree.tscn")
	var other_tree: MarbleTree = tree_scene.instantiate()
	_world.flora.add_child(other_tree)
	other_tree.age.age = other_tree.maturity
	other_tree.update_visuals()

	tree.tree_size = 0.5

	var other_trunk_shape: CylinderShape3D = other_tree.trunk_collision.shape as CylinderShape3D
	var other_warp_shape: SphereShape3D = other_tree.warp_detector_collision.shape as SphereShape3D
	assert_float(other_trunk_shape.height).is_equal_approx(10.0, 0.0001)
	assert_float(other_warp_shape.radius).is_equal_approx(0.95, 0.0001)
	assert_that(other_tree.tree_visuals.scale).is_equal(Vector3.ONE)


func test_growth_timeout_advances_age_and_turn_and_mature_tree_skips_non_march_growth() -> void:
	var tree: MarbleTree = _create_tree()
	tree.warp_speed = 2.0
	tree.growth_timer.wait_time = 3.0
	tree._on_growth_timer_timeout()

	assert_float(tree.age.age).is_equal(6.0)
	assert_int(tree.turn).is_equal(2)

	tree.maturity = 0
	tree.age.age = MarbleAge.SECONDS_IN_MONTH
	tree._start_turn([])
	assert_that(tree.apples).is_empty()


func test_persistence_round_trip_restores_tree_state() -> void:
	var tree: MarbleTree = _create_tree()
	tree.name = "SavedTree"
	tree.age.age = float(tree.maturity) * 0.6
	tree.turn = 7
	tree.warp_speed = 4.0
	tree.chop_stage = 3
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	tree.transform = expected_transform

	var data: Dictionary = tree.get_data()
	assert_str(data.name).is_equal("SavedTree")
	assert_str(data.transform).is_equal(var_to_str(expected_transform))
	assert_float(data.age).is_equal(tree.age.age)
	assert_int(data.turn).is_equal(7)
	assert_float(data.warp_speed).is_equal(4.0)
	assert_int(data.chop_stage).is_equal(3)

	var old_scaled_transform: Transform3D = Transform3D(Basis.from_scale(Vector3.ONE * 0.5), Vector3.ZERO)
	tree.load_pre_ready({"transform": var_to_str(old_scaled_transform)})
	tree.load_post_ready({"age": 10.0, "warp_speed": 8.0, "turn": 2, "chop_stage": 1, "apples": []})
	assert_that(tree.transform.origin).is_equal(Vector3.ZERO)
	assert_that(tree.scale).is_equal(Vector3.ONE)
	assert_that(tree.tree_visuals.scale).is_equal(Vector3.ONE * 0.01)
	assert_float(tree.age.age).is_equal(10.0)
	assert_float(tree.warp_speed).is_equal(8.0)
	assert_int(tree.turn).is_equal(2)
	assert_int(tree.chop_stage).is_equal(1)
	tree.load_post_ready({})
	assert_float(tree.age.age).is_equal(10.0)


func test_calculate_warp_uses_closest_monument_and_resets_without_one() -> void:
	var tree: MarbleTree = _create_tree()
	var near_monument: WarpMonument = WarpMonument.SCENE.instantiate()
	near_monument.add_child(near_monument.age)
	add_child(near_monument)
	var far_monument: WarpMonument = WarpMonument.SCENE.instantiate()
	far_monument.add_child(far_monument.age)
	add_child(far_monument)
	near_monument.warp_speed = 8
	far_monument.warp_speed = 60
	near_monument.position = Vector3(2.0, 0.0, 0.0)
	far_monument.position = Vector3(10.0, 0.0, 0.0)
	tree.warp_detector.warp_monuments = {"near": near_monument, "far": far_monument}

	tree.calculate_warp()
	assert_float(tree.warp_speed).is_equal(8.0)

	tree.warp_detector.warp_monuments.clear()
	tree.calculate_warp()
	assert_float(tree.warp_speed).is_equal(1.0)
