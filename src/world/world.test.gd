# GdUnit generated TestSuite
#class_name WorldTest
extends GdUnitTestSuite
@warning_ignore('unused_parameter')
@warning_ignore('return_value_discarded')

# TestSuite generated from
const __source: String = 'res://src/world/world.gd'

var _game: Node
var _network_apis: Array[SceneMultiplayer] = []
var _test_client_connected: bool = false


class StubWorld extends World:
	func get_ground_y(_x: float, _z: float) -> float:
		return 4.5


func after_test() -> void:
	if is_instance_valid(_game):
		get_tree().root.remove_child(_game)
		_game.free()
	for api: SceneMultiplayer in _network_apis:
		if api.multiplayer_peer:
			var peer: MultiplayerPeer = api.multiplayer_peer
			api.multiplayer_peer = null
			peer.close()
	_network_apis.clear()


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


func _create_world_with_spawner(parent: Node, spawner_name: String, spawn_container: String) -> World:
	var world: World = World.new()
	world.name = "World"
	for container_name: String in ["Characters", "Flora", "Fauna", "WarpMonuments", "Items", "Terra"]:
		var container: Node3D = Node3D.new()
		container.name = container_name
		container.unique_name_in_owner = true
		world.add_child(container)
		container.owner = world
	var spawner: MultiplayerSpawner = MultiplayerSpawner.new()
	spawner.name = spawner_name
	spawner.spawn_path = NodePath("../" + spawn_container)
	world.add_child(spawner)
	spawner.owner = world
	parent.add_child(world)
	return world


func _on_test_client_connected() -> void:
	_test_client_connected = true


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


func test_world_spawners_register_all_spawnable_scene_groups() -> void:
	_game = Node.new()
	_game.name = "Game"
	get_tree().root.add_child(_game)
	var world: World = preload("res://src/world/world.tscn").instantiate()
	world.name = "World"
	_game.add_child(world)

	assert_int((world.get_node("CharacterSpawner") as MultiplayerSpawner).get_spawnable_scene_count()).is_equal(1)
	assert_int((world.get_node("FloraSpawner") as MultiplayerSpawner).get_spawnable_scene_count()).is_equal(9)
	assert_int((world.get_node("FaunaMultiplayerSpawner") as MultiplayerSpawner).get_spawnable_scene_count()).is_equal(1)
	assert_int((world.get_node("WarpMonumentSpawner") as MultiplayerSpawner).get_spawnable_scene_count()).is_equal(1)
	assert_int((world.get_node("ItemsMultiplayerSpawner") as MultiplayerSpawner).get_spawnable_scene_count()).is_equal(3)
	assert_int((world.get_node("TerraMultiplayerSpawner") as MultiplayerSpawner).get_spawnable_scene_count()).is_equal(3)


func _create_host_and_client_worlds(spawner_name: String, spawn_container: String) -> Array[World]:
	_game = Node.new()
	_game.name = "Game"
	var client: Client = preload("res://src/client/client.tscn").instantiate() as Client
	var server: Server = preload("res://src/server/server.tscn").instantiate() as Server
	var main_menu: MarbleWindow = preload("res://src/window/window.tscn").instantiate() as MarbleWindow
	var host: Node = Node.new()
	host.name = "Host"
	var game_world: World = World.new()
	game_world.name = "World"
	for container_name: String in ["Characters", "Flora", "Fauna", "WarpMonuments", "Items", "Terra"]:
		var container: Node3D = Node3D.new()
		container.name = container_name
		container.unique_name_in_owner = true
		game_world.add_child(container)
		container.owner = game_world
	_game.add_child(game_world)
	_game.add_child(host)
	_game.add_child(client)
	_game.add_child(server)
	server.name = "Server"
	_game.add_child(main_menu)
	main_menu.name = "MainMenu"
	get_tree().root.add_child(_game)
	var server_api: SceneMultiplayer = SceneMultiplayer.new()
	var client_api: SceneMultiplayer = SceneMultiplayer.new()
	_network_apis = [client_api, server_api]
	get_tree().set_multiplayer(server_api, NodePath("/root/Game/Host"))
	get_tree().set_multiplayer(client_api, NodePath("/root/Game/Client"))
	var host_world: World = _create_world_with_spawner(host, spawner_name, spawn_container)
	var client_world: World = _create_world_with_spawner(client, spawner_name, spawn_container)
	return [host_world, client_world]


func _connect_host_and_client() -> void:

	var port: int = randi_range(30000, 50000)
	var server_peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	assert_int(server_peer.create_server(port, 1)).is_equal(OK)
	var client_peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	assert_int(client_peer.create_client("127.0.0.1", port)).is_equal(OK)
	var client_api: SceneMultiplayer = _network_apis[0]
	var server_api: SceneMultiplayer = _network_apis[1]
	_test_client_connected = false
	client_api.connected_to_server.connect(_on_test_client_connected)
	server_api.multiplayer_peer = server_peer
	client_api.multiplayer_peer = client_peer

	var connection_deadline: int = Time.get_ticks_msec() + 5000
	while not _test_client_connected and Time.get_ticks_msec() < connection_deadline:
		await get_tree().process_frame
	assert_bool(_test_client_connected).is_true()


func _wait_for_tree(world: World, tree_name: String) -> MarbleTree:
	var deadline: int = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		var tree: MarbleTree = world.flora.get_node_or_null(NodePath(tree_name)) as MarbleTree
		if tree:
			tree.world = world
			tree.flora = world.flora
			return tree
		await get_tree().process_frame
	return null


func _add_host_tree(world: World, tree_name: String, maturity_ratio: float) -> MarbleTree:
	var tree: MarbleTree = EntityRegistry.get_definition(&"tree").scene.instantiate() as MarbleTree
	tree.name = tree_name
	tree.position = Vector3(3.0, 4.0, 5.0)
	world.flora.add_child(tree)
	tree.world = world
	tree.flora = world.flora
	tree.age.age = tree.maturity * maturity_ratio
	tree.update_visuals()
	return tree


func _wait_for_tree_state(tree: MarbleTree, expected_size: float, expected_chop_stage: int) -> void:
	var deadline: int = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		if is_equal_approx(tree.tree_size, expected_size) and tree.chop_stage == expected_chop_stage:
			return
		await get_tree().process_frame
	assert_float(tree.tree_size).is_equal_approx(expected_size, 0.0001)
	assert_int(tree.chop_stage).is_equal(expected_chop_stage)


func test_enet_client_shows_trees_at_host_size() -> void:
	var worlds: Array[World] = _create_host_and_client_worlds("FloraSpawner", "Flora")
	var existing_tree: MarbleTree = _add_host_tree(worlds[0], "ExistingTree", 1.0)
	existing_tree.chop_stage = 3
	await _connect_host_and_client()
	var new_tree: MarbleTree = _add_host_tree(worlds[0], "NewTree", 0.5)

	var client_existing: MarbleTree = await _wait_for_tree(worlds[1], "ExistingTree")
	var client_new: MarbleTree = await _wait_for_tree(worlds[1], "NewTree")
	assert_object(client_existing).is_not_null()
	assert_object(client_new).is_not_null()
	if not client_existing or not client_new:
		return
	await _wait_for_tree_state(client_existing, existing_tree.tree_size, existing_tree.chop_stage)
	await _wait_for_tree_state(client_new, new_tree.tree_size, new_tree.chop_stage)
	assert_float(client_existing.position.distance_to(existing_tree.position)).is_less_equal(0.01)
	assert_float(client_existing.tree_visuals.scale.x).is_equal_approx(1.0, 0.0001)
	assert_bool(client_existing.meshes[0].visible).is_false()
	assert_bool(client_existing.meshes[3].visible).is_true()
	assert_float(client_new.tree_visuals.scale.x).is_equal_approx(0.5, 0.0001)
	assert_float((client_new.trunk_collision.shape as CylinderShape3D).height).is_equal_approx(5.0, 0.0001)


func test_enet_spawner_replicates_registered_entity_to_client() -> void:
	var worlds: Array[World] = _create_host_and_client_worlds("TerraMultiplayerSpawner", "Terra")
	var host_world: World = worlds[0]
	var client_world: World = worlds[1]
	await _connect_host_and_client()

	var fence: Fence = EntityRegistry.get_definition(&"fence").scene.instantiate() as Fence
	fence.name = "NetworkFence"
	fence.position = Vector3(3.0, 4.0, 5.0)
	host_world.terra.add_child(fence)
	var replication_deadline: int = Time.get_ticks_msec() + 5000
	var replicated_fence: Fence
	while Time.get_ticks_msec() < replication_deadline:
		replicated_fence = client_world.terra.get_node_or_null(NodePath(String(fence.name))) as Fence
		if replicated_fence:
			break
		await get_tree().process_frame
	assert_object(replicated_fence).is_not_null()
	if replicated_fence:
		assert_float(replicated_fence.position.distance_to(fence.position)).is_less_equal(0.01)
