# GdUnit generated TestSuite
#class_name WorldTest
extends GdUnitTestSuite
@warning_ignore('unused_parameter')
@warning_ignore('return_value_discarded')

# TestSuite generated from
const __source: String = 'res://src/world/world.gd'
const WorldScene: PackedScene = preload("res://src/world/world.tscn")

var _game: Node


class StubWorld extends World:
	var high_ground_for_positive_x: bool = false

	func get_ground_y(_x: float, _z: float) -> float:
		if high_ground_for_positive_x and _x > 0.0:
			return 5.0
		return 4.5


func after_test() -> void:
	if is_instance_valid(_game):
		get_tree().root.remove_child(_game)
		_game.free()


func _create_stub_world() -> StubWorld:
	_game = Node.new()
	_game.name = "Game"
	get_tree().root.add_child(_game)
	var world: StubWorld = StubWorld.new()
	world.name = "World"
	for container_name: String in ["Characters", "Flora", "Fauna", "WarpMonuments", "Items", "Terra"]:
		var container: Node3D = Node3D.new()
		container.name = container_name
		container.unique_name_in_owner = true
		world.add_child(container)
		container.owner = world
	_game.add_child(world)
	return world


func _assert_container_has_multiplayer_spawner(
		spawner_name: String, container_name: String, expected_scene_count: int
) -> void:
	var world: World = auto_free(WorldScene.instantiate())
	var spawner: MultiplayerSpawner = world.get_node(spawner_name) as MultiplayerSpawner

	assert_that(spawner.spawn_path).is_equal(NodePath("../" + container_name))
	assert_int(spawner.get_spawnable_scene_count()).is_equal(expected_scene_count)
	for scene_index: int in range(spawner.get_spawnable_scene_count()):
		assert_bool(ResourceLoader.exists(spawner.get_spawnable_scene(scene_index))).is_true()


func test_flora_are_configured_for_multiplayer_spawning() -> void:
	_assert_container_has_multiplayer_spawner("FloraSpawner", "Flora", 9)


func test_fauna_are_configured_for_multiplayer_spawning() -> void:
	_assert_container_has_multiplayer_spawner("FaunaMultiplayerSpawner", "Fauna", 1)


func test_items_are_configured_for_multiplayer_spawning() -> void:
	_assert_container_has_multiplayer_spawner("ItemsMultiplayerSpawner", "Items", 4)


func test_get_ground_y() -> void:
	# Verify get_ground_y returns the floor collision height
	var world_scene: PackedScene = preload("res://src/world/world.tscn")
	_game = Node.new()
	_game.name = "Game"
	get_tree().root.add_child(_game)
	var world: World = world_scene.instantiate()
	world.name = "World"
	_game.add_child(world)
	# Need to wait a physics frame for the space state to be available
	await get_tree().physics_frame
	var y: float = world.get_ground_y(0.0, 0.0)
	# The world scene has a floor collision shape at y=-6
	assert_float(y).is_equal_approx(23.139923,.00001)


func test_underworld_raiser_only_moves_nodes_below_ground() -> void:
	var world: StubWorld = _create_stub_world()
	var first_node: Node3D = Node3D.new()
	var second_node: Node3D = Node3D.new()
	world.items.add_child(first_node)
	world.items.add_child(second_node)
	first_node.position = Vector3(1.0, -10.0, 2.0)
	second_node.position = Vector3(-3.0, 20.0, 7.0)

	world.underworld_raiser([first_node, second_node])

	assert_float(first_node.position.y).is_equal(4.5)
	assert_float(second_node.position.y).is_equal(20.0)


func test_underworld_raiser_keeps_all_object_bounds_above_terrain() -> void:
	var world: StubWorld = _create_stub_world()
	world.high_ground_for_positive_x = true
	var object: Node3D = Node3D.new()
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE * 2.0
	mesh.mesh = box
	object.add_child(mesh)
	var body: StaticBody3D = StaticBody3D.new()
	var collision_shape: CollisionShape3D = CollisionShape3D.new()
	var collision_box: BoxShape3D = BoxShape3D.new()
	collision_box.size = Vector3.ONE * 4.0
	collision_shape.shape = collision_box
	body.add_child(collision_shape)
	object.add_child(body)
	world.items.add_child(object)

	world.underworld_raiser([object])

	assert_float(object.global_position.y).is_equal_approx(7.0, 0.0001)
	for x: float in [-2.0, 2.0]:
		for y: float in [-2.0, 2.0]:
			for z: float in [-2.0, 2.0]:
				var point: Vector3 = collision_shape.global_transform * Vector3(x, y, z)
				assert_bool(point.y >= world.get_ground_y(point.x, point.z)).is_true()


func test_physics_process_recovers_objects_in_all_world_containers() -> void:
	var world: StubWorld = _create_stub_world()

	var fallen_nodes: Array[Node3D] = []
	for container: Node in [world.characters, world.flora, world.fauna, world.warp_monuments, world.items, world.terra]:
		var fallen_node: Node3D
		if container == world.terra:
			fallen_node = RigidBody3D.new()
			(fallen_node as RigidBody3D).linear_velocity = Vector3.DOWN * 5.0
		else:
			fallen_node = Node3D.new()
		container.add_child(fallen_node)
		fallen_node.global_position = Vector3(1.0, -10.0, 2.0)
		fallen_nodes.append(fallen_node)

	world._physics_process(1.0)

	for fallen_node: Node3D in fallen_nodes:
		assert_float(fallen_node.global_position.y).is_equal(4.5)
	assert_that((fallen_nodes.back() as RigidBody3D).linear_velocity).is_equal(Vector3.ZERO)
