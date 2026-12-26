class_name World
extends Node3D

const UNDERWORLD_CHECK_INTERVAL: float = 0.5

@onready var characters: Node = %Characters
@onready var flora: Node = %Flora
@onready var fauna: Node = %Fauna
@onready var terra: Node = %Terra
@onready var warp_monuments: Node = %WarpMonuments
@onready var items: Node3D = $Items

var _underworld_check_elapsed: float = 0.0


func _physics_process(delta: float) -> void:
	if not visible:
		return

	_underworld_check_elapsed += delta
	if _underworld_check_elapsed < UNDERWORLD_CHECK_INTERVAL:
		return
	_underworld_check_elapsed = 0.0
	_check_underworld()


func _check_underworld() -> void:
	for container: Node in [characters, flora, fauna, warp_monuments, items, terra]:
		underworld_raiser(container.get_children())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		print("world quit")


func get_ground_y(x: float, z: float) -> float:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = Vector3(x, 100, z)  # Start high up
	var end: Vector3 = Vector3(x, -100, z)  # Point down
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, end)
	query.collision_mask = 1
	var result: Dictionary = space_state.intersect_ray(query)
	if result:
		return result.position.y
	return 0.0  # Default if nothing hit


func underworld_raiser(nodes: Array) -> void:
	for n: Node3D in nodes:
		if is_inside_tree() and n.get_multiplayer_authority() != multiplayer.get_unique_id():
			continue

		var node_position: Vector3 = n.global_position
		var world_bounds: AABB = _get_world_bounds(n)
		var ground_y: float = _get_highest_ground_y(world_bounds)
		var vertical_offset: float = ground_y - world_bounds.position.y
		if vertical_offset <= 0.0:
			continue

		node_position.y += vertical_offset
		n.global_position = node_position
		if n is RigidBody3D:
			var rigid_body: RigidBody3D = n as RigidBody3D
			rigid_body.linear_velocity = Vector3.ZERO
			rigid_body.angular_velocity = Vector3.ZERO
		elif n is CharacterBody3D:
			var character_body: CharacterBody3D = n as CharacterBody3D
			character_body.velocity = Vector3.ZERO


func _get_world_bounds(node: Node3D) -> AABB:
	var geometry_nodes: Array[Node] = [node]
	for child: Node in node.find_children("*", "VisualInstance3D", true, false):
		geometry_nodes.append(child)
	for child: Node in node.find_children("*", "CollisionShape3D", true, false):
		geometry_nodes.append(child)

	var bounds: AABB
	var has_bounds: bool = false
	for geometry_node: Node in geometry_nodes:
		var local_bounds: AABB
		if geometry_node is VisualInstance3D:
			local_bounds = (geometry_node as VisualInstance3D).get_aabb()
		elif geometry_node is CollisionShape3D:
			var collision_shape: CollisionShape3D = geometry_node as CollisionShape3D
			if not collision_shape.shape:
				continue
			var debug_mesh: Mesh = collision_shape.shape.get_debug_mesh()
			if not debug_mesh:
				continue
			local_bounds = debug_mesh.get_aabb()
		else:
			continue

		var geometry_bounds: AABB = _transform_aabb(local_bounds, (geometry_node as Node3D).global_transform)
		if has_bounds:
			bounds = bounds.merge(geometry_bounds)
		else:
			bounds = geometry_bounds
			has_bounds = true

	if has_bounds:
		return bounds
	return AABB(node.global_position, Vector3.ZERO)


func _transform_aabb(local_bounds: AABB, global_transform: Transform3D) -> AABB:
	var first_point: Vector3 = global_transform * local_bounds.get_endpoint(0)
	var minimum: Vector3 = first_point
	var maximum: Vector3 = first_point
	for endpoint_index: int in range(1, 8):
		var point: Vector3 = global_transform * local_bounds.get_endpoint(endpoint_index)
		minimum = minimum.min(point)
		maximum = maximum.max(point)
	return AABB(minimum, maximum - minimum)


func _get_highest_ground_y(bounds: AABB) -> float:
	var terrain: Node3D = get_node_or_null("Terrain") as Node3D
	var grid_origin: Vector3 = terrain.global_position if terrain else Vector3.ZERO
	var x_samples: Array[float] = _get_ground_sample_coordinates(bounds.position.x, bounds.end.x, grid_origin.x)
	var z_samples: Array[float] = _get_ground_sample_coordinates(bounds.position.z, bounds.end.z, grid_origin.z)
	var highest_ground_y: float = -INF
	for x: float in x_samples:
		for z: float in z_samples:
			highest_ground_y = maxf(highest_ground_y, get_ground_y(x, z))
	return highest_ground_y


func _get_ground_sample_coordinates(minimum: float, maximum: float, grid_origin: float) -> Array[float]:
	var coordinates: Array[float] = [minimum]
	if maximum > minimum:
		coordinates.append(maximum)
	var sample: float = ceilf((minimum - grid_origin) / 0.5) * 0.5 + grid_origin
	while sample < maximum:
		if sample > minimum:
			coordinates.append(sample)
		sample += 0.5
	return coordinates
