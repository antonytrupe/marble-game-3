class_name TreeVisualBatchTest
extends GdUnitTestSuite

const TREE_VISUAL_BATCH_SCRIPT: Script = preload("res://src/tree/tree_visual_batch.gd")
const LEAF_INSTANCE_COUNT: int = 5

var _root: Node3D
var _camera: Camera3D
var _batch: Node3D
var _tree: BatchTree


class BatchTree extends Node3D:
	var chop_stage: int = 0

	func get_leaf_global_transform(leaf_index: int) -> Transform3D:
		return global_transform * Transform3D(Basis.IDENTITY, Vector3(float(leaf_index), 0.0, 0.0))


func after_test() -> void:
	if is_instance_valid(_root):
		get_tree().root.remove_child(_root)
		_root.free()


func test_foliage_lod_does_not_flicker_near_distance_boundary() -> void:
	_root = Node3D.new()
	_root.name = "TreeVisualBatchTestRoot"
	get_tree().root.add_child(_root)
	_camera = Camera3D.new()
	_root.add_child(_camera)
	_camera.make_current()
	_batch = Node3D.new()
	_batch.set_script(TREE_VISUAL_BATCH_SCRIPT)
	_root.add_child(_batch)
	_tree = BatchTree.new()
	_tree.position.x = 121.0
	var tree_visuals: Node3D = Node3D.new()
	tree_visuals.name = "TreeVisuals"
	_tree.add_child(tree_visuals)
	_root.add_child(_tree)
	_batch.call("register_tree", _tree)
	await get_tree().process_frame
	await get_tree().process_frame

	assert_int(_batch.call("get_leaf_instance_count", true)).is_equal(LEAF_INSTANCE_COUNT)
	assert_int(_batch.call("get_leaf_instance_count", false)).is_equal(0)

	_tree.position.x = 500.0
	_batch.call("update_tree", _tree)
	await get_tree().process_frame
	await get_tree().process_frame
	var low_detail_multimesh: MultiMesh = _batch.get("_low_detail_leaf_multimesh")
	assert_bool(low_detail_multimesh.custom_aabb.has_point(Vector3(500.0, 0.0, 0.0))).is_true()
	assert_bool(low_detail_multimesh.custom_aabb.has_point(Vector3(121.0, 0.0, 0.0))).is_false()
	var trunk_multimesh: MultiMesh = _batch.get("_trunk_multimeshes")[0]
	assert_bool(trunk_multimesh.custom_aabb.has_point(Vector3(500.0, 5.0, 0.0))).is_true()
	assert_bool(trunk_multimesh.custom_aabb.has_point(Vector3(121.0, 5.0, 0.0))).is_false()

	_tree.position.x = 121.0
	_batch.call("update_tree", _tree)
	await get_tree().process_frame
	await get_tree().process_frame

	_camera.position.x = 2.0
	_batch.call("_process", 0.25)
	assert_bool(_batch.get("_rebuild_queued")).is_false()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(_batch.call("get_leaf_instance_count", true)).is_equal(LEAF_INSTANCE_COUNT)
	assert_int(_batch.call("get_leaf_instance_count", false)).is_equal(0)
	var previous_low_detail_multimesh: MultiMesh = _batch.get("_low_detail_leaf_multimesh")

	_camera.position.x = 12.0
	_batch.call("_process", 0.25)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(_batch.call("get_leaf_instance_count", true)).is_equal(0)
	assert_int(_batch.call("get_leaf_instance_count", false)).is_equal(LEAF_INSTANCE_COUNT)
	assert_bool(_batch.get("_low_detail_leaf_multimesh") == previous_low_detail_multimesh).is_false()
	assert_int(previous_low_detail_multimesh.instance_count).is_equal(LEAF_INSTANCE_COUNT)