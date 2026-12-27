extends Node3D

const LEAF_MESH: SphereMesh = preload("res://src/tree/leafball.tres")
const LOW_DETAIL_LEAF_MESH: SphereMesh = preload("res://src/tree/leafball_low_detail.tres")
const LEAF_INSTANCE_COUNT: int = 5
const LOW_DETAIL_DISTANCE: float = 120.0
const LOW_DETAIL_HYSTERESIS: float = 10.0
const TRUNK_STAGE_COUNT: int = 11
const GROUNDING_EXEMPT_GROUP: StringName = &"grounding_exempt"

var _trees: Array[Node3D] = []
var _leaf_multimesh: MultiMesh
var _leaf_multimesh_instance: MultiMeshInstance3D
var _low_detail_leaf_multimesh: MultiMesh
var _low_detail_leaf_multimesh_instance: MultiMeshInstance3D
var _trunk_multimeshes: Array[MultiMesh] = []
var _trunk_multimesh_instances: Array[MultiMeshInstance3D] = []
var _tree_low_detail: Dictionary = {}
var _rebuild_queued: bool = false
var _lod_check_time: float = 0.0
var _last_camera_position: Vector3
var _has_last_camera_position: bool = false


func _ready() -> void:
	add_to_group(GROUNDING_EXEMPT_GROUP)
	_leaf_multimesh = MultiMesh.new()
	_leaf_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_leaf_multimesh.mesh = LEAF_MESH
	_leaf_multimesh_instance = MultiMeshInstance3D.new()
	_leaf_multimesh_instance.name = "LeafMultiMesh"
	_leaf_multimesh_instance.multimesh = _leaf_multimesh
	_leaf_multimesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_leaf_multimesh_instance)
	_low_detail_leaf_multimesh = MultiMesh.new()
	_low_detail_leaf_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_low_detail_leaf_multimesh.mesh = LOW_DETAIL_LEAF_MESH
	_low_detail_leaf_multimesh_instance = MultiMeshInstance3D.new()
	_low_detail_leaf_multimesh_instance.name = "LowDetailLeafMultiMesh"
	_low_detail_leaf_multimesh_instance.multimesh = _low_detail_leaf_multimesh
	_low_detail_leaf_multimesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_low_detail_leaf_multimesh_instance)


func register_tree(tree: Node3D) -> void:
	if _trunk_multimeshes.is_empty():
		_initialize_trunk_batches()
	if not _trees.has(tree):
		_trees.append(tree)
		_queue_rebuild()


func update_tree(tree: Node3D) -> void:
	if _trees.has(tree):
		_queue_rebuild()


func unregister_tree(tree: Node3D) -> void:
	if _trees.has(tree):
		_trees.erase(tree)
		_tree_low_detail.erase(tree)
		_queue_rebuild()


func get_trunk_stage_instance_count(stage: int) -> int:
	if stage < 0 or stage >= _trunk_multimeshes.size():
		return 0
	return _trunk_multimeshes[stage].instance_count


func get_leaf_instance_count(low_detail: bool) -> int:
	if low_detail:
		return _low_detail_leaf_multimesh.instance_count
	return _leaf_multimesh.instance_count


func _initialize_trunk_batches() -> void:
	var trunk_material: StandardMaterial3D = StandardMaterial3D.new()
	trunk_material.albedo_color = Color(0.22004125, 0.16201201, 0.0674784, 1.0)
	for stage: int in range(TRUNK_STAGE_COUNT):
		var source_mesh: CapsuleMesh = CapsuleMesh.new()
		source_mesh.radius = 1.0
		source_mesh.height = 10.0 - float(stage) * 0.1
		source_mesh.radial_segments = 16
		source_mesh.rings = 4
		source_mesh.material = trunk_material
		var trunk_multimesh: MultiMesh = MultiMesh.new()
		trunk_multimesh.transform_format = MultiMesh.TRANSFORM_3D
		trunk_multimesh.mesh = source_mesh
		var trunk_instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
		trunk_instance.name = "TrunkMultiMesh%d" % stage
		trunk_instance.multimesh = trunk_multimesh
		trunk_instance.material_override = trunk_material
		trunk_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(trunk_instance)
		_trunk_multimeshes.append(trunk_multimesh)
		_trunk_multimesh_instances.append(trunk_instance)


func _queue_rebuild() -> void:
	if _rebuild_queued:
		return
	_rebuild_queued = true
	call_deferred("_rebuild")


func _process(delta: float) -> void:
	_lod_check_time += delta
	if _lod_check_time < 0.25:
		return
	_lod_check_time = 0.0
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera:
		return
	if _has_last_camera_position and camera.global_position.distance_to(_last_camera_position) < 1.0:
		return
	_last_camera_position = camera.global_position
	_has_last_camera_position = true
	if _has_lod_changes(camera):
		_queue_rebuild()


func _has_lod_changes(camera: Camera3D) -> bool:
	for tree: Node3D in _trees:
		if not is_instance_valid(tree) or not tree.is_inside_tree():
			continue
		var distance: float = tree.global_position.distance_to(camera.global_position)
		var low_detail: bool = _get_tree_low_detail(tree, distance)
		if low_detail != _tree_low_detail.get(tree, low_detail):
			return true
	return false


func _get_tree_low_detail(tree: Node3D, distance: float) -> bool:
	if not _tree_low_detail.has(tree):
		return distance >= LOW_DETAIL_DISTANCE
	var was_low_detail: bool = _tree_low_detail[tree]
	if was_low_detail:
		return distance >= LOW_DETAIL_DISTANCE - LOW_DETAIL_HYSTERESIS
	return distance > LOW_DETAIL_DISTANCE + LOW_DETAIL_HYSTERESIS


func _rebuild() -> void:
	_rebuild_queued = false
	var active_trees: Array[Node3D] = []
	for tree: Node3D in _trees:
		if is_instance_valid(tree) and tree.is_inside_tree():
			active_trees.append(tree)
	_trees = active_trees
	for tree: Node3D in _tree_low_detail.keys():
		if not _trees.has(tree):
			_tree_low_detail.erase(tree)
	var batch_inverse: Transform3D = global_transform.affine_inverse()
	var high_detail_trees: Array[Node3D] = []
	var low_detail_trees: Array[Node3D] = []
	var camera: Camera3D = get_viewport().get_camera_3d()
	for tree: Node3D in _trees:
		var distance: float = tree.global_position.distance_to(camera.global_position) if camera else 0.0
		var low_detail: bool = _get_tree_low_detail(tree, distance) if camera else false
		_tree_low_detail[tree] = low_detail
		if low_detail:
			low_detail_trees.append(tree)
		else:
			high_detail_trees.append(tree)
	_leaf_multimesh = _build_leaf_batch(LEAF_MESH, high_detail_trees, batch_inverse)
	_low_detail_leaf_multimesh = _build_leaf_batch(LOW_DETAIL_LEAF_MESH, low_detail_trees, batch_inverse)
	_leaf_multimesh_instance.multimesh = _leaf_multimesh
	_low_detail_leaf_multimesh_instance.multimesh = _low_detail_leaf_multimesh
	for stage: int in range(_trunk_multimeshes.size()):
		var stage_trees: Array[Node3D] = []
		for tree: Node3D in _trees:
			if int(tree.get("chop_stage")) == stage:
				stage_trees.append(tree)
		var trunk_multimesh: MultiMesh = _trunk_multimeshes[stage]
		trunk_multimesh.instance_count = stage_trees.size()
		var trunk_bounds: AABB
		var has_trunk_bounds: bool = false
		for tree_index: int in range(stage_trees.size()):
			var tree: Node3D = stage_trees[tree_index]
			var tree_visuals: Node3D = tree.get_node("TreeVisuals") as Node3D
			var trunk_position: Vector3 = Vector3(0.0, 5.0 + float(stage) * 0.05, 0.0)
			var trunk_transform: Transform3D = batch_inverse * tree_visuals.global_transform \
				* Transform3D(Basis.IDENTITY, trunk_position)
			trunk_multimesh.set_instance_transform(tree_index, trunk_transform)
			var instance_bounds: AABB = trunk_transform * trunk_multimesh.mesh.get_aabb()
			if has_trunk_bounds:
				trunk_bounds = trunk_bounds.merge(instance_bounds)
			else:
				trunk_bounds = instance_bounds
				has_trunk_bounds = true
		trunk_multimesh.custom_aabb = trunk_bounds if has_trunk_bounds else AABB()
	if camera:
		_last_camera_position = camera.global_position
		_has_last_camera_position = true


func _build_leaf_batch(mesh: Mesh, trees: Array[Node3D], batch_inverse: Transform3D) -> MultiMesh:
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = trees.size() * LEAF_INSTANCE_COUNT
	var instance_index: int = 0
	var leaf_bounds: AABB
	var has_leaf_bounds: bool = false
	var leaf_mesh_bounds: AABB = multimesh.mesh.get_aabb()
	for tree: Node3D in trees:
		for leaf_index: int in range(LEAF_INSTANCE_COUNT):
			var leaf_transform: Transform3D = tree.call("get_leaf_global_transform", leaf_index)
			var instance_transform: Transform3D = batch_inverse * leaf_transform
			multimesh.set_instance_transform(instance_index, instance_transform)
			var instance_bounds: AABB = instance_transform * leaf_mesh_bounds
			if has_leaf_bounds:
				leaf_bounds = leaf_bounds.merge(instance_bounds)
			else:
				leaf_bounds = instance_bounds
				has_leaf_bounds = true
			instance_index += 1
	multimesh.custom_aabb = leaf_bounds if has_leaf_bounds else AABB()
	return multimesh