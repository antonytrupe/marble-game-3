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


func _enter_tree() -> void:
	var definitions: Array[EntityDef] = EntityRegistry.get_definitions()
	for child: Node in get_children():
		if not child is MultiplayerSpawner:
			continue
		var spawner: MultiplayerSpawner = child as MultiplayerSpawner
		var spawn_root: Node = spawner.get_node_or_null(spawner.spawn_path)
		spawner.clear_spawnable_scenes()
		if not spawn_root:
			continue
		for definition: EntityDef in definitions:
			if definition.container == StringName(spawn_root.name):
				spawner.add_spawnable_scene(definition.scene.resource_path)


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
		var ground_y: float = get_ground_y(node_position.x, node_position.z)
		if node_position.y >= ground_y:
			continue

		node_position.y = ground_y
		n.global_position = node_position
		if n is RigidBody3D:
			var rigid_body: RigidBody3D = n as RigidBody3D
			rigid_body.linear_velocity = Vector3.ZERO
			rigid_body.angular_velocity = Vector3.ZERO
		elif n is CharacterBody3D:
			var character_body: CharacterBody3D = n as CharacterBody3D
			character_body.velocity = Vector3.ZERO
