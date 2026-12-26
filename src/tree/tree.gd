class_name MarbleTree
extends StaticBody3D


const APPLE_SCENE: PackedScene = preload("res://src/apple/apple_3d.tscn")
const SCENE: PackedScene = preload("res://src/tree/tree.tscn")

@export var maturity: int = MarbleAge.SECONDS_IN_YEAR * 8
@export var warp_speed: float = 1
@export_range(0.01, 1.0, 0.001) var tree_size: float = 1.0:
	set = _set_tree_size
@export_range(0, 1) var chop_progress: float = 0
@export var chop_stage: int = 0:
	set = _set_chop_stage

var turn: int = 0
var apples: Array = []
var _pending_apple_names: Dictionary = {}
var _base_trunk_height: float
var _base_trunk_radius: float
var _base_trunk_collision_y: float
var _base_warp_detector_radius: float
var _base_highlight_y: float

@onready var meshes: Array[MeshInstance3D] = [
	%TrunkMesh0, %TrunkMesh1, %TrunkMesh2, %TrunkMesh3, %TrunkMesh4, %TrunkMesh5,
	%TrunkMesh6, %TrunkMesh7, %TrunkMesh8, %TrunkMesh9, %TrunkMesh10,
	]
@onready var age: MarbleAge = %MarbleAge
@onready var tree_visuals: Node3D = %TreeVisuals
@onready var warp_detector: WarpDetector = $WarpDetectorArea3D
@onready var warp_detector_collision: CollisionShape3D = $WarpDetectorArea3D/WarpDetectorCollisionShape3D
@onready var label_3d: Label3D = %Label3D
@onready var flora: Node = $/root/Game/World/Flora
@onready var left_leaves: MeshInstance3D = %LeftLeaves
@onready var front_leaves: MeshInstance3D = %FrontLeaves
@onready var right_leaves: MeshInstance3D = %RightLeaves
@onready var back_leaves: MeshInstance3D = %BackLeaves
@onready var trunk_collision: CollisionShape3D = %TrunkCollision
@onready var highlight_mesh: MeshInstance3D = %HighlightMeshInstance3D
@onready var server: Server = $/root/Game/Server
@onready var world: World = $/root/Game/World
@onready var growth_timer: Timer = $GrowthTimer


func _ready() -> void:
	var trunk_shape: CylinderShape3D = trunk_collision.shape as CylinderShape3D
	var warp_shape: SphereShape3D = warp_detector_collision.shape as SphereShape3D
	_base_trunk_height = trunk_shape.height
	_base_trunk_radius = trunk_shape.radius
	_base_trunk_collision_y = trunk_collision.position.y
	_base_warp_detector_radius = warp_shape.radius
	_base_highlight_y = highlight_mesh.position.y
	# The growth timer handles age updates on the server to avoid running logic every frame.
	if is_server():
		growth_timer.timeout.connect(_on_growth_timer_timeout)
		# Stagger the first timer tick by a random amount up to its wait_time.
		# This prevents all trees from updating on the exact same frame, spreading the load.
		growth_timer.start(randf_range(0.0, growth_timer.wait_time))
	update_visuals()
	_apply_chop_stage()


func update_visuals() -> void:
	var r: float = float(age.age) / float(maturity)
	var s: float = clampf(r, .01, 1.0)
	tree_size = s
	label_3d.text = "Age:%.f\nWarp:%.f\nScale:%.2f" % [age.age, warp_speed, tree_size]


func _set_tree_size(value: float) -> void:
	var new_size: float = clampf(value, 0.01, 1.0)
	if is_equal_approx(tree_size, new_size):
		return
	tree_size = new_size
	if is_node_ready():
		_apply_tree_size()


func _apply_tree_size() -> void:
	var size_vector: Vector3 = Vector3.ONE * tree_size
	tree_visuals.scale = size_vector
	var trunk_shape: CylinderShape3D = trunk_collision.shape as CylinderShape3D
	trunk_collision.position.y = _base_trunk_collision_y * tree_size
	trunk_shape.height = _base_trunk_height * tree_size
	trunk_shape.radius = _base_trunk_radius * tree_size
	var warp_shape: SphereShape3D = warp_detector_collision.shape as SphereShape3D
	warp_shape.radius = _base_warp_detector_radius * tree_size
	highlight_mesh.position.y = _base_highlight_y * tree_size
	highlight_mesh.scale = size_vector


func _on_growth_timer_timeout() -> void:
	# This function only runs on the server, as connected in _ready().
	age.age += growth_timer.wait_time * warp_speed
	update_visuals()
	_check_for_turn_updates()


func _start_turn(_turns: Array) -> void:
	#print('starting turn %.f'%turn)
	#if the tree mature, then it can grow apples
	if age.age > maturity:
		#apples start growing in March
		if age.get_month() == 0:
			var i: int = randi_range(1, 3200)
			if i == 1:
				#pass
				_add_apple()


func _check_for_turn_updates() -> void:
	@warning_ignore("narrowing_conversion")
	var new_turn: int = age.age / MarbleAge.SECONDS_IN_TURN + 1
	if new_turn > self.turn:
		_start_turn(range(self.turn + 1, new_turn + 1))
		self.turn = new_turn


func _set_chop_stage(v: int) -> void:
	chop_stage = v
	if is_node_ready():
		_apply_chop_stage()


func _apply_chop_stage() -> void:
	for i: int in range(meshes.size()):
		meshes[i].visible = i == chop_stage


func can_perform_action(verb: Action.Verb) -> Dictionary:
	if verb != Action.Verb.CHOP:
		return Action.make_result(false, [], Action.REASON_UNSUPPORTED_ACTION)
	if chop_progress >= 1.0 or (not meshes.is_empty() and chop_stage >= meshes.size()):
		return Action.make_result(false, [], Action.REASON_TREE_ALREADY_FELLED)
	return Action.make_result(true)


func chop(_hand: MarbleCharacter.INTERACT, _o: Array) -> Dictionary:
	#print('tree chop')
	var validation: Dictionary = can_perform_action(Action.Verb.CHOP)
	if not validation["success"]:
		return validation
	# The number of chops depends on the size of the tree.
	var min_chops: float = 1.0
	var max_chops: float = 40.0
	var total_chops: float = lerp(min_chops, max_chops, tree_size)
	chop_progress += 1.0 / total_chops

	chop_progress = clampf(chop_progress, 0.0, 1.0)
	chop_stage = floori(chop_progress * (meshes.size() - 0))
	#if chop_stage < meshes.size():
		#chop_stage += 1

	if chop_stage >= meshes.size():
		#spawn stump and log
		server.spawn_stump(position, tree_size)
		server.spawn_log(position + Vector3(0, 1, 0) * tree_size, tree_size)
		#l.log_scale=tree_size

		for apple: Apple3D in apples:
			apple.fall()
		var entity_key: String = Persistance.get_entity_key_for(self)
		queue_free()
		Persistance.delete.emit(entity_key)
	return Action.make_result(true)


func get_object_verbs(subject_verbs: Array[Action.Verb]) -> Array[Callable]:
	var verbs: Array[Callable] = []
	if subject_verbs.has(Action.Verb.CHOP):
		verbs.append(chop)
	return verbs


func _add_apple() -> void:
	#print("add apple")
	var x: float = randf_range(-1.0, 1.0)
	var y: float = randf_range(-1.0, 1.0)
	var z: float = randf_range(-1.0, 1.0)
	var p: Vector3 = Vector3(x, y, z).normalized()
	var leaf_radius: float = left_leaves.mesh.radius * tree_size

	var apple: Apple3D = APPLE_SCENE.instantiate()
	apple.name = apple.name + "%010d" % randi()
	apple.tree = self
	match randi_range(0, 3):
		0:
			p.x = - abs(p.x)
			apple.position = left_leaves.global_position + p * leaf_radius
		1:
			p.x = abs(p.x)
			apple.position = right_leaves.global_position + p * leaf_radius
		2:
			p.z = - abs(p.z)
			apple.position = front_leaves.global_position + p * leaf_radius
		3:
			p.z = abs(p.z)
			apple.position = back_leaves.global_position + p * leaf_radius
	flora.add_child(apple)
	apples.append(apple)


func is_server() -> bool:
	return multiplayer.is_server()


func get_data() -> Dictionary:
	var data: Dictionary = {
		"name": name,
		"parent": str(get_parent().get_path()) if get_parent() else "",
		"scene_file_path": get_scene_file_path(),
		"transform": var_to_str(transform),
		"age": age.age,
		"turn": turn,
		"warp_speed": warp_speed,
		"chop_stage": chop_stage,
		"apples": apples.map(func(a: Apple3D) -> String: return a.name)
	}
	return data


func load_pre_ready(data: Dictionary) -> void:
	if "transform" in data:
		transform = str_to_var(data.transform)
		scale = Vector3.ONE


func load_post_ready(data: Dictionary) -> void:
	if "age" in data:
		age.age = data.age
		update_visuals()
	if "warp_speed" in data:
		warp_speed = data.warp_speed
	if "turn" in data:
		turn = data.turn
	if "chop_stage" in data:
		chop_stage = data.chop_stage
	if world.flora.child_entered_tree.is_connected(_on_flora_child_entered):
		world.flora.child_entered_tree.disconnect(_on_flora_child_entered)
	_pending_apple_names.clear()
	var saved_apple_names: Array = data.get("apples", [])
	for apple_name_value: Variant in saved_apple_names:
		var apple_name: String = str(apple_name_value)
		var apple: Apple3D = world.flora.find_child(apple_name, true, false) as Apple3D
		if apple:
			_link_apple(apple)
		else:
			_pending_apple_names[apple_name] = true
	if not _pending_apple_names.is_empty():
		world.flora.child_entered_tree.connect(_on_flora_child_entered)


func _on_flora_child_entered(child: Node) -> void:
	if not child is Apple3D or not _pending_apple_names.has(child.name):
		return
	_link_apple(child as Apple3D)
	_pending_apple_names.erase(child.name)
	if _pending_apple_names.is_empty():
		world.flora.child_entered_tree.disconnect(_on_flora_child_entered)


func _link_apple(apple: Apple3D) -> void:
	if apples.has(apple):
		return
	apple.tree = self
	apples.append(apple)


func calculate_warp() -> void:
	var closest: WarpMonument = null
	#var closest_distance=0
	for w: WarpMonument in warp_detector.warp_monuments.values():
		var distance: float = w.position.distance_to(position)
		if !closest or distance < closest.position.distance_to(position):
			closest = w
			#closest_distance=distance
	if closest:
		warp_speed = closest.warp_speed
	else:
		warp_speed = 1
