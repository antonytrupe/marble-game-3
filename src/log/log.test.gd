class_name MarbleLogTest
extends GdUnitTestSuite

const LOG_SCENE: PackedScene = preload("res://src/log/log.tscn")
const CLIENT_SCENE: PackedScene = preload("res://src/client/client.tscn")
const MAIN_MENU_SCENE: PackedScene = preload("res://src/window/window.tscn")

var _game: Node
var _server: Server


func before_test() -> void:
	_game = Node.new()
	_game.name = "Game"
	var client: Client = CLIENT_SCENE.instantiate()
	client.name = "Client"
	var world: World = mock(World)
	world.name = "World"
	for child_name: String in ["Characters", "Flora", "Fauna", "Terra", "WarpMonuments"]:
		_add_unique_child(world, child_name)
	var items: Node3D = Node3D.new()
	items.name = "Items"
	world.add_child(items)
	_server = mock(Server, CALL_REAL_FUNC)
	_server.name = "Server"
	_add_unique_child(_server, "UI", Control.new())
	_add_unique_child(_server, "Players")
	var main_menu: Node = MAIN_MENU_SCENE.instantiate()
	main_menu.name = "MainMenu"
	_game.add_child(client)
	_game.add_child(world)
	_game.add_child(_server)
	_game.add_child(main_menu)
	get_tree().root.add_child(_game)


func after_test() -> void:
	if is_instance_valid(_game):
		get_tree().root.remove_child(_game)
		_game.free()


func _add_unique_child(parent: Node, child_name: String, child: Node = null) -> Node:
	if child == null:
		child = Node.new()
	child.name = child_name
	child.unique_name_in_owner = true
	parent.add_child(child)
	child.owner = parent
	return child


func test_get_object_verbs_returns_requested_verbs_only() -> void:
	var instance: MarbleLog = auto_free(LOG_SCENE.instantiate())
	var verbs: Array[Callable] = instance.get_object_verbs([Action.Verb.SAW, Action.Verb.PICK_UP])
	var methods: Array = verbs.map(
		func(verb: Callable) -> Action.Verb: return Action.get_verb_from_method(verb.get_method())
	)

	assert_that(methods).is_equal([Action.Verb.SAW, Action.Verb.PICK_UP])
	assert_that(instance.get_object_verbs([Action.Verb.UNKNOWN])).is_empty()


func test_pick_up_returns_the_log() -> void:
	var instance: MarbleLog = auto_free(LOG_SCENE.instantiate())

	var result: Dictionary = instance.pick_up(MarbleCharacter.INTERACT.RIGHT, [])
	assert_bool(result["success"]).is_true()
	assert_that(result["objects"]).is_equal([instance])


func test_get_data_includes_log_state() -> void:
	var instance: MarbleLog = auto_free(LOG_SCENE.instantiate())
	instance.name = "TestLog"
	instance.transform = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	instance.log_scale = 0.35

	var data: Dictionary = instance.get_data()
	assert_str(data.name).is_equal("TestLog")
	assert_str(data.parent).is_empty()
	assert_str(data.transform).is_equal(var_to_str(instance.transform))
	assert_float(data.log_scale).is_equal_approx(0.35, 0.0001)


func test_get_data_uses_parent_path_when_attached() -> void:
	var parent: Node3D = Node3D.new()
	parent.name = "LogParent"
	add_child(parent)
	var instance: MarbleLog = LOG_SCENE.instantiate()
	instance.name = "NestedLog"
	parent.add_child(instance)

	assert_str(instance.get_data().parent).is_equal(str(parent.get_path()))


func test_load_pre_ready_restores_transform_and_log_scale() -> void:
	var instance: MarbleLog = auto_free(LOG_SCENE.instantiate())
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))
	instance.load_pre_ready({"transform": var_to_str(expected_transform), "log_scale": 0.35})

	assert_that(instance.transform).is_equal(expected_transform)
	assert_float(instance.log_scale).is_equal_approx(0.35, 0.0001)


func test_load_pre_ready_leaves_missing_fields_unchanged() -> void:
	var instance: MarbleLog = auto_free(LOG_SCENE.instantiate())
	var existing_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(4.0, 5.0, 6.0))
	instance.transform = existing_transform
	instance.log_scale = 0.6
	instance.load_pre_ready({})
	instance.load_post_ready({})

	assert_that(instance.transform).is_equal(existing_transform)
	assert_float(instance.log_scale).is_equal_approx(0.6, 0.0001)


func test_scene_has_persistence_group_and_capsule_collision() -> void:
	var instance: MarbleLog = auto_free(LOG_SCENE.instantiate())
	var collision: CollisionShape3D = instance.get_node("CollisionShape3D") as CollisionShape3D

	assert_bool(instance.is_in_group("persist")).is_true()
	assert_bool(collision.shape is CapsuleShape3D).is_true()
	assert_float((collision.shape as CapsuleShape3D).radius).is_equal(1.0)
	assert_float((collision.shape as CapsuleShape3D).height).is_equal(9.0)


func test_debug_forwards_arguments_to_debug_signal() -> void:
	var instance: MarbleLog = auto_free(LOG_SCENE.instantiate())
	var received: Array[Array] = []
	var listener: Callable = func(args: Array) -> void: received.append(args)
	Debug.debug.connect(listener)

	instance.debug("log", 7)

	Debug.debug.disconnect(listener)
	assert_that(received).is_equal([["log", 7]])


func test_saw_spawns_cant_and_deletes_persisted_log() -> void:
	var instance: MarbleLog = LOG_SCENE.instantiate()
	instance.name = "SawedLog"
	add_child(instance)
	instance.server = mock(Server)
	var deleted_keys: Array[String] = []
	var listener: Callable = func(entity_key: String) -> void: deleted_keys.append(entity_key)
	Persistance.delete.connect(listener)
	var expected_key: String = Persistance.get_entity_key_for(instance)

	var result: Dictionary = instance.saw(MarbleCharacter.INTERACT.RIGHT, [])

	Persistance.delete.disconnect(listener)
	assert_bool(result["success"]).is_true()
	assert_that(result["objects"]).is_empty()
	assert_bool(instance.is_queued_for_deletion()).is_true()
	assert_that(deleted_keys).is_equal([expected_key])
	verify(instance.server).spawn_cant(instance.transform, instance.scale.x)


func test_is_server_uses_current_multiplayer_role() -> void:
	var instance: MarbleLog = LOG_SCENE.instantiate()
	add_child(instance)

	assert_bool(instance.is_server()).is_true()


func test_is_server_returns_false_for_an_enet_client_peer() -> void:
	var instance: MarbleLog = LOG_SCENE.instantiate()
	add_child(instance)
	var previous_peer: MultiplayerPeer = instance.multiplayer.multiplayer_peer
	var client_peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	client_peer.create_client("127.0.0.1", 9999)
	instance.multiplayer.multiplayer_peer = client_peer

	assert_bool(instance.is_server()).is_false()

	instance.multiplayer.multiplayer_peer = previous_peer
	client_peer.close()


func test_ready_clamps_scale_and_handles_vertical_and_fallen_logs() -> void:

	var vertical: MarbleLog = LOG_SCENE.instantiate()
	vertical.freeze = true
	vertical.log_scale = 2.0
	add_child(vertical)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_float(vertical.scale.x).is_equal_approx(1.0, 0.0001)
	assert_float(vertical.scale.y).is_equal_approx(1.0, 0.0001)
	assert_float(vertical.scale.z).is_equal_approx(1.0, 0.0001)
	assert_bool(vertical.freeze).is_false()

	var fallen: MarbleLog = LOG_SCENE.instantiate()
	fallen.transform.basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	fallen.freeze = true
	fallen.log_scale = 0.0
	add_child(fallen)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_float(fallen.scale.x).is_equal_approx(0.01, 0.0001)
	assert_float(fallen.scale.y).is_equal_approx(0.01, 0.0001)
	assert_float(fallen.scale.z).is_equal_approx(0.01, 0.0001)
	assert_bool(fallen.freeze).is_true()

	var diagonal: MarbleLog = LOG_SCENE.instantiate()
	diagonal.transform.basis = Basis().rotated(Vector3.FORWARD, PI / 3.0)
	diagonal.freeze = true
	diagonal.log_scale = 0.5
	add_child(diagonal)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_float(diagonal.scale.x).is_equal_approx(0.5, 0.0001)
	assert_float(diagonal.scale.y).is_equal_approx(0.5, 0.0001)
	assert_float(diagonal.scale.z).is_equal_approx(0.5, 0.0001)
	assert_bool(diagonal.freeze).is_true()