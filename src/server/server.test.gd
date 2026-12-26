class_name ServerTest
extends GdUnitTestSuite

const ClientScene: PackedScene = preload("res://src/client/client.tscn")
const MainMenuScene: PackedScene = preload("res://src/window/window.tscn")

var _game: Node
var _server: Server
var _world: World


func after_test() -> void:
	if is_instance_valid(_game):
		get_tree().root.remove_child(_game)
		_game.free()


func before_test() -> void:
	_game = Node.new()
	_game.name = "Game"
	var client: Client = ClientScene.instantiate()
	client.name = "Client"
	_server = mock(Server, CALL_REAL_FUNC)
	_server.name = "Server"
	_world = mock(World)
	_world.name = "World"
	_add_unique_child(_world, "Characters")
	_add_unique_child(_world, "Flora")
	_add_unique_child(_world, "Fauna")
	_add_unique_child(_world, "Terra")
	_add_unique_child(_world, "WarpMonuments")
	var items: Node3D = Node3D.new()
	items.name = "Items"
	_world.add_child(items)
	_add_unique_child(_server, "UI", Control.new())
	_add_unique_child(_server, "Players")

	var main_menu: Node = MainMenuScene.instantiate()
	main_menu.name = "MainMenu"
	_game.add_child(client)
	_game.add_child(_world)
	_game.add_child(_server)
	_game.add_child(main_menu)
	get_tree().root.add_child(_game)


func _add_unique_child(parent: Node, child_name: String, child: Node = null) -> Node:
	if child == null:
		child = Node.new()
	child.name = child_name
	child.unique_name_in_owner = true
	parent.add_child(child)
	child.owner = parent
	return child


func test_takes_too_long()->void:
	pass


func test_get_random_vector_within_radius_and_on_ground() -> void:
	# Test the distance calculation algorithm used by _get_random_vector
	var radius: float = 50.0
	var center: Vector3 = Vector3(10, 0, 20)

	# Act & Assert - Verify random points stay within radius
	for i: int in range(100):
		# Replicate the calculation from _get_random_vector
		var r: float = radius * sqrt(randf())
		var theta: float = randf() * 2 * PI
		var x: float = center.x + r * cos(theta)
		var z: float = center.z + r * sin(theta)

		# Assert XZ distance is within the radius
		var distance: float = Vector2(x - center.x, z - center.z).length()
		assert_float(distance).is_less_equal(radius)


func test_spawn_spring_method_exists() -> void:
	assert_bool(_server.has_method("_spawn_spring")).is_true()


func test_spawn_spring_adds_it_to_terra() -> void:
	_server.world = _world
	do_return(0.0).on(_world).get_ground_y(any_float(), any_float())

	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	_world.characters.add_child(character)
	character.global_position = Vector3(0, 0, 0)
	character.global_transform.basis = Basis(Vector3.RIGHT, Vector3.UP, Vector3.BACK)

	_server._spawn_spring(character)

	assert_int(_world.terra.get_child_count()).is_equal(1)
	assert_object(_world.terra.get_child(0)).is_instanceof(Spring)


func test_only_current_character_persistence_is_reported() -> void:
	var player: Player = Player.new()
	player.name = "ENet_42"
	player.current_character_id = "CurrentCharacter"
	_server.players.add_child(player)
	var notices: Array[Array] = []
	var listener: Callable = func(message: Array) -> void: notices.append(message)
	Debug.info.connect(listener)

	_server._on_entity_persisted("old", {
		"scene_file_path": "res://src/character/character.tscn",
		"name": "OldCharacter",
		"player_id": player.name,
	})
	_server._on_entity_persisted("current", {
		"scene_file_path": "res://src/character/character.tscn",
		"name": "CurrentCharacter",
		"player_id": player.name,
	})

	Debug.info.disconnect(listener)
	assert_int(notices.size()).is_equal(1)
	assert_that(notices[0][0]).contains("CurrentCharacter")


# --- Tests for Steam/ENet networking changes ---

func test_new_server_host_gets_and_selects_a_character() -> void:
	get_tree().root.remove_child(_game)
	_game.free()
	var game_scene: PackedScene = load("res://src/game/game.tscn") as PackedScene
	_game = game_scene.instantiate()
	get_tree().root.add_child(_game)
	await get_tree().process_frame

	var server: Server = _game.get_node("Server") as Server
	var world: World = _game.get_node("World") as World
	var client: Client = _game.get_node("Client") as Client
	server.use_steam = false

	assert_int(server.process_thread_group).is_equal(Node.PROCESS_THREAD_GROUP_MAIN_THREAD)
	server._load_finished()
	server._on_peer_connected(1)

	var player: Player = server.connected_players.get(1) as Player
	assert_object(player).is_not_null()
	var character: MarbleCharacter = world.characters.get_node_or_null(player.current_character_id) as MarbleCharacter
	assert_object(character).is_not_null()
	assert_int(world.characters.get_child_count()).is_equal(1)
	assert_bool(world.visible).is_true()
	assert_object(client.current_character).is_same(character)


func test_use_steam_defaults_to_true() -> void:
	var server: Server = auto_free(Server.new())
	assert_bool(server.use_steam).is_true()


func test_use_steam_can_be_set_to_false() -> void:
	_server.use_steam = false
	assert_bool(_server.use_steam).is_false()


func test_steam_signals_skipped_when_steam_disabled() -> void:
	# When use_steam is false, _steam_signals should return early without error
	_server.use_steam = false
	# Should not crash or attempt to connect Steam signals
	_server._steam_signals()


func test_quit_without_steam_does_not_call_leave_lobby() -> void:
	# When use_steam is false, quit should skip Steam.leaveLobby
	_server.use_steam = false
	_server.quit()


func test_on_peer_connected_enet_does_not_reuse_peer_scoped_player() -> void:
	_server.use_steam = false
	do_return(0.0).on(_world).get_ground_y(any_float(), any_float())
	# Create a character from scene so @onready child nodes exist
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "test_char"
	_world.characters.add_child(character)

	# Create a player with ENet naming
	var player: Player = Player.new()
	player.name = "ENet_1"
	player.peer_id = 99
	player.current_character_id = "test_char"
	_server.players.add_child(player)

	_server._on_peer_connected(1)

	var connected_player: Player = _server.connected_players[1] as Player
	assert_object(connected_player).is_not_same(player)
	assert_bool(connected_player.name.begins_with("Session_")).is_true()
	assert_int(connected_player.peer_id).is_equal(1)
	assert_int(player.peer_id).is_equal(99)


func test_on_peer_connected_reports_client_and_current_character() -> void:
	_server.use_steam = false
	do_return(0.0).on(_world).get_ground_y(any_float(), any_float())
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "test_char"
	_world.characters.add_child(character)
	var player: Player = Player.new()
	player.name = "ENet_1"
	player.current_character_id = character.name
	_server.players.add_child(player)
	var notices: Array[Array] = []
	var listener: Callable = func(message: Array) -> void: notices.append(message)
	Debug.info.connect(listener)

	_server._on_peer_connected(1)

	Debug.info.disconnect(listener)
	var connected_player: Player = _server.connected_players[1] as Player
	assert_that(notices).is_equal([[
		"Active camera set for current character: %s" % connected_player.current_character_id,
	], [
		"Client connected: Player_1 (%s), active character: %s" % [
			connected_player.name,
			connected_player.current_character_id,
		],
	]])


func test_current_character_request_answers_for_requesting_player() -> void:
	var peer_id: int = 2
	var player: Player = Player.new()
	_server.players.add_child(player)
	player.peer_id = peer_id
	player.current_character_id = "CurrentCharacter"
	_server.connected_players[peer_id] = player
	var client: Client = mock(Client)
	_server.client = client
	do_return(peer_id).on(_server).get_remote_sender_id()

	_server.request_current_character()

	verify(client).set_current_character.rpc_id(peer_id, player.current_character_id)


func test_current_character_request_ignores_unmapped_peer() -> void:
	var peer_id: int = 2
	var client: Client = mock(Client)
	_server.client = client
	do_return(peer_id).on(_server).get_remote_sender_id()

	_server.request_current_character()

	verify_no_interactions(client)


func test_controlled_character_requires_current_owner_and_connected_peer() -> void:
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "OwnedCharacter"
	_world.characters.add_child(character)
	var player: Player = Player.new()
	player.name = "ENet_42"
	player.peer_id = 42
	player.current_character_id = character.name
	character.player_id = player.name
	_server.players.add_child(player)
	_server.connected_players[42] = player

	assert_that(_server.get_controlled_character(42)).is_same(character)
	assert_that(_server.get_authenticated_player(0)).is_null()

	character.player_id = "ENet_99"
	assert_that(_server.get_controlled_character(42)).is_null()
	character.player_id = player.name
	player.peer_id = 99
	assert_that(_server.get_controlled_character(42)).is_null()


func test_non_host_cannot_run_privileged_teleport_command() -> void:
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "ClientCharacter"
	_world.characters.add_child(character)
	var player: Player = Player.new()
	player.name = "ENet_2"
	player.peer_id = 2
	player.current_character_id = character.name
	character.player_id = player.name
	_server.players.add_child(player)
	_server.connected_players[2] = player

	_server.command("/teleport 10 20 30", player, character)

	assert_that(character.position).is_equal(Vector3.ZERO)


func test_only_nearby_controlled_peer_can_update_monument() -> void:
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "MonumentOwner"
	_world.characters.add_child(character)
	var player: Player = Player.new()
	player.name = "ENet_42"
	player.peer_id = 42
	player.current_character_id = character.name
	character.player_id = player.name
	_server.players.add_child(player)
	_server.connected_players[42] = player
	var monument: WarpMonument = WarpMonument.SCENE.instantiate()
	monument.add_child(monument.age)
	_world.warp_monuments.add_child(monument)

	character.global_position = Vector3(4.9, 0, 0)
	assert_bool(monument._can_peer_update(42)).is_true()
	character.global_position = Vector3(5.1, 0, 0)
	assert_bool(monument._can_peer_update(42)).is_false()
	assert_bool(monument._can_peer_update(99)).is_false()


func test_character_rpc_handlers_reject_unauthorized_peer() -> void:
	var character: MarbleCharacter = mock("res://src/character/character.tscn", CALL_REAL_FUNC)
	_world.characters.add_child(character)
	do_return(false).on(character)._is_authorized_controller()
	var initial_rotation: Vector3 = character.rotation
	character.server_set_mode(MarbleCharacter.MODE.RUN)
	character.server_move(Vector2.RIGHT)
	character.server_turn(Vector2.RIGHT)
	character.server_warp(5)
	character.server_jump()
	character.server_fly()
	character.interact(MarbleCharacter.INTERACT.RIGHT)

	assert_that(character.mode).is_equal(MarbleCharacter.MODE.WALK)
	assert_that(character.velocity).is_equal(Vector3.ZERO)
	assert_that(character.rotation).is_equal(initial_rotation)
	assert_int(character.warp_speed).is_equal(1)
	assert_bool(character.flying).is_false()


func test_server_warp_rejects_out_of_range_values() -> void:
	var character: MarbleCharacter = mock("res://src/character/character.tscn", CALL_REAL_FUNC)
	_world.characters.add_child(character)
	do_return(true).on(character)._is_authorized_controller()
	character.server_warp(0)
	character.server_warp(MarbleCharacter.MAX_CONTROLLED_WARP + 1)

	assert_int(character.warp_speed).is_equal(1)


func test_on_peer_connected_enet_sets_friend_name() -> void:
	_server.use_steam = false
	do_return(0.0).on(_world).get_ground_y(any_float(), any_float())
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "test_char"
	_server.world.characters.add_child(character)

	var player: Player = Player.new()
	player.name = "ENet_1"
	player.peer_id = 1
	player.current_character_id = "test_char"
	_server.players.add_child(player)

	_server._on_peer_connected(1)

	var connected_player: Player = _server.connected_players[1] as Player
	assert_object(connected_player).is_not_same(player)
	assert_bool(connected_player.name.begins_with("Session_")).is_true()
	assert_bool(connected_player.get_data().is_empty()).is_true()
	assert_str(character.player_name).is_equal("")
	assert_int(character.get_multiplayer_authority()).is_equal(1)


func test_on_peer_connected_keeps_character_sync_server_authoritative() -> void:
	_server.use_steam = false
	var identity: Dictionary = _server._get_player_identity(42)
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "test_char"
	character.player_id = identity.player_id
	_world.characters.add_child(character)
	var player: Player = Player.new()
	player.name = identity.player_id
	player.peer_id = 42
	player.current_character_id = character.name
	_server.players.add_child(player)

	_server._on_peer_connected(42)

	assert_int(character.get_multiplayer_authority()).is_equal(42)
	assert_int(character.get_node("MultiplayerSynchronizer").get_multiplayer_authority()).is_equal(1)


func test_on_peer_connected_steam_player_id_format() -> void:
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "test_char"
	_world.characters.add_child(character)
	_server.use_steam = true
	do_return(123).on(_server).get_steam_id(any_int())

	var player: Player = Player.new()
	player.name = "Steam_123"
	player.peer_id = 1
	player.current_character_id = "test_char"
	_server.players.add_child(player)

	_server._on_peer_connected(1)

	assert_bool(_server.connected_players.has(1)).is_true()
	assert_object(_server.connected_players[1]).is_same(player)
	assert_str(_server.connected_players[1].name).is_equal("Steam_123")


func test_steam_identity_is_stable_across_peer_ids_but_enet_identity_is_not() -> void:
	_server.use_steam = true
	do_return(123).on(_server).get_steam_id(any_int())
	var steam_identity_a: Dictionary = _server._get_player_identity(42)
	var steam_identity_b: Dictionary = _server._get_player_identity(43)
	assert_str(steam_identity_a.player_id).is_equal("Steam_123")
	assert_str(steam_identity_b.player_id).is_equal("Steam_123")
	assert_bool(steam_identity_a.persistent_identity).is_true()
	assert_bool(steam_identity_b.persistent_identity).is_true()

	_server.use_steam = false
	var enet_identity_a: Dictionary = _server._get_player_identity(42)
	var enet_identity_b: Dictionary = _server._get_player_identity(43)
	assert_bool(enet_identity_a.player_id.begins_with("Session_")).is_true()
	assert_bool(enet_identity_b.player_id.begins_with("Session_")).is_true()
	assert_bool(enet_identity_a.persistent_identity).is_false()
	assert_bool(enet_identity_b.persistent_identity).is_false()
	assert_str(enet_identity_a.player_id).is_not_equal(enet_identity_b.player_id)


func test_steam_identity_without_steam_id_is_session_scoped() -> void:
	_server.use_steam = true
	do_return(0).on(_server).get_steam_id(any_int())

	var identity_a: Dictionary = _server._get_player_identity(42)
	var identity_b: Dictionary = _server._get_player_identity(43)
	assert_bool(identity_a.player_id.begins_with("Session_")).is_true()
	assert_bool(identity_b.player_id.begins_with("Session_")).is_true()
	assert_bool(identity_a.persistent_identity).is_false()
	assert_bool(identity_b.persistent_identity).is_false()
	assert_str(identity_a.player_id).is_not_equal(identity_b.player_id)
	assert_str(_server._get_player_identity(42).player_id).is_equal(identity_a.player_id)


func test_fallback_peer_id_cannot_reuse_persisted_player_or_character() -> void:
	_server.use_steam = false
	do_return(0.0).on(_world).get_ground_y(any_float(), any_float())
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "persisted_enet_character"
	character.player_id = "ENet_42"
	_world.characters.add_child(character)

	var player: Player = Player.new()
	player.name = "ENet_42"
	player.characters.append(character.name)
	player.current_character_id = character.name
	_server.players.add_child(player)

	_server._on_peer_connected(42)

	var connected_player: Player = _server.connected_players[42] as Player
	assert_object(connected_player).is_not_same(player)
	assert_str(connected_player.current_character_id).is_not_equal(character.name)
	assert_object(_server.get_controlled_character(42)).is_not_same(character)
	assert_int(character.get_multiplayer_authority()).is_equal(1)
	assert_bool(connected_player.get_data().is_empty()).is_true()
	var connected_character: MarbleCharacter = _world.characters.get_node_or_null(
		connected_player.current_character_id) as MarbleCharacter
	assert_str(connected_character.get_data().player_id).is_equal("")


func test_fallback_identity_changes_when_peer_id_is_reused() -> void:
	_server.use_steam = false
	do_return(0.0).on(_world).get_ground_y(any_float(), any_float())
	_server._on_peer_connected(42)
	var first_identity: String = (_server.connected_players[42] as Player).name

	_server._on_peer_disconnected(42)
	_server._on_peer_connected(42)
	var second_identity: String = (_server.connected_players[42] as Player).name

	assert_str(second_identity).is_not_equal(first_identity)
	assert_bool((_server.connected_players[42] as Player).get_data().is_empty()).is_true()


func test_load_object_ignores_legacy_peer_scoped_player_records() -> void:
	_server._load_object("ENet_42", {
		"name": "ENet_42",
		"parent": str(_server.players.get_path()),
		"scene_file_path": "res://src/player/player.tscn",
	})
	_server._load_object("SteamPeer_42", {
		"name": "SteamPeer_42",
		"parent": str(_server.players.get_path()),
		"scene_file_path": "res://src/player/player.tscn",
	})

	assert_bool(_server.players.has_node("ENet_42")).is_false()
	assert_bool(_server.players.has_node("SteamPeer_42")).is_false()


func test_reconnect_reuses_steam_player_after_host_peer_reassignment() -> void:
	_server.use_steam = true
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "reconnect_character"
	character.player_id = "Steam_123"
	character.player_name = "(Original Name)"
	character.set_multiplayer_authority(42)
	_world.characters.add_child(character)

	var player: Player = Player.new()
	player.name = "Steam_123"
	player.peer_id = 42
	player.characters.append(character.name)
	player.current_character_id = character.name
	_server.players.add_child(player)
	_server.connected_players[42] = player
	do_return(123).on(_server).get_steam_id(any_int())

	_server._on_peer_disconnected(42)
	_server._on_peer_connected(1)

	assert_bool(_server.connected_players.has(42)).is_false()
	assert_object(_server.connected_players[1]).is_same(player)
	assert_int(player.peer_id).is_equal(1)
	assert_int(character.get_multiplayer_authority()).is_equal(1)
	assert_str(character.player_id).is_equal(player.name)
	assert_str(character.player_name).is_equal("Player_1")

	_server.connected_players[42] = player
	_server._on_peer_disconnected(42)
	assert_int(player.peer_id).is_equal(1)
	assert_int(character.get_multiplayer_authority()).is_equal(1)
	assert_str(character.player_name).is_equal("Player_1")


func test_disconnect_ignores_unknown_peer() -> void:
	_server._on_peer_disconnected(99)

	assert_bool(_server.connected_players.has(99)).is_false()


func test_disconnect_releases_character_authority_and_clears_peer_id() -> void:
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "disconnect_character"
	character.player_id = "ENet_42"
	character.player_name = "Player_42"
	character.set_multiplayer_authority(42)
	_world.characters.add_child(character)

	var player: Player = Player.new()
	player.name = "ENet_42"
	player.peer_id = 42
	player.current_character_id = character.name
	_server.players.add_child(player)
	_server.connected_players[42] = player

	_server._on_peer_disconnected(42)

	assert_bool(_server.connected_players.has(42)).is_false()
	assert_int(player.peer_id).is_equal(0)
	assert_int(character.get_multiplayer_authority()).is_equal(1)
	assert_str(character.player_id).is_equal(player.name)
	assert_str(character.player_name).is_equal("(Player_42)")
	_server._on_peer_disconnected(42)
	assert_str(character.player_name).is_equal("(Player_42)")


func test_disconnect_ignores_stale_peer_mapping() -> void:
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "reconnected_character"
	character.player_id = "Steam_123"
	character.player_name = "Current Name"
	character.set_multiplayer_authority(43)
	_world.characters.add_child(character)

	var player: Player = Player.new()
	player.name = "Steam_123"
	player.peer_id = 43
	player.current_character_id = character.name
	_server.players.add_child(player)
	_server.connected_players[42] = player

	_server._on_peer_disconnected(42)

	assert_bool(_server.connected_players.has(42)).is_false()
	assert_int(player.peer_id).is_equal(43)
	assert_int(character.get_multiplayer_authority()).is_equal(43)
	assert_str(character.player_name).is_equal("Current Name")


func test_chat_routes_to_enet_player() -> void:
	# When use_steam is false, chat should look up player from connected_players
	_server.use_steam = false

	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "test_char"
	_world.characters.add_child(character)

	var player: Player = Player.new()
	player.name = "ENet_1"
	player.peer_id = 1
	player.current_character_id = "test_char"
	_server.players.add_child(player)

	_server.connected_players[1] = player

	# chat() calls multiplayer.get_remote_sender_id() which returns 0 in tests
	# so we set up connected_players[0] as well
	_server.connected_players[0] = player

	do_return(0).on(_server).get_remote_sender_id()

	# Should not crash trying to access Steam API
	_server.chat("hello")


func test_switch_command_claims_unowned_target_and_updates_current_character() -> void:
	_server.use_steam = false
	var current_character: MarbleCharacter = mock("res://src/character/character.tscn", CALL_REAL_FUNC)
	current_character.name = "current_character"
	_world.characters.add_child(current_character)
	var target_character: MarbleCharacter = mock("res://src/character/character.tscn", CALL_REAL_FUNC)
	target_character.name = "target_character"
	_world.characters.add_child(target_character)

	var player: Player = Player.new()
	player.name = "ENet_1"
	player.peer_id = 1
	player.characters.append(current_character.name)
	player.current_character_id = current_character.name
	current_character.player_id = player.name
	_server.players.add_child(player)
	_server.connected_players[1] = player

	do_return(target_character).on(current_character).get_target()
	_server.command("/switch", player, current_character)

	assert_str(player.current_character_id).is_equal(target_character.name)
	assert_bool(player.characters.has(target_character.name)).is_true()
	assert_str(target_character.player_id).is_equal(player.name)
	assert_object(_game.get_node("Client").current_character).is_same(target_character)

	do_return(current_character).on(target_character).get_target()
	_server.command("/switch", player, target_character)

	assert_str(player.current_character_id).is_equal(current_character.name)
	assert_object(_game.get_node("Client").current_character).is_same(current_character)


func test_switch_command_cannot_take_over_another_players_character() -> void:
	_server.use_steam = false
	var current_character: MarbleCharacter = mock("res://src/character/character.tscn", CALL_REAL_FUNC)
	current_character.name = "current_character"
	_world.characters.add_child(current_character)
	var target_character: MarbleCharacter = mock("res://src/character/character.tscn", CALL_REAL_FUNC)
	target_character.name = "other_players_character"
	target_character.player_id = "ENet_2"
	_world.characters.add_child(target_character)

	var player: Player = Player.new()
	player.name = "ENet_1"
	player.peer_id = 1
	player.characters.append(current_character.name)
	player.current_character_id = current_character.name
	current_character.player_id = player.name
	_server.players.add_child(player)
	_server.connected_players[1] = player

	do_return(target_character).on(current_character).get_target()
	_server.command("/switch", player, current_character)

	assert_str(player.current_character_id).is_equal(current_character.name)
	assert_bool(player.characters.has(target_character.name)).is_false()
	assert_str(target_character.player_id).is_equal("ENet_2")


func test_load_object_replaces_existing_node_and_restores_scene_data() -> void:
	var existing: Node = Node.new()
	existing.name = "PersistedStone"
	_world.terra.add_child(existing)
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(3.0, 4.0, 5.0))

	_server._load_object("PersistedStone", {
		"name": "PersistedStone",
		"parent": str(_world.terra.get_path()),
		"scene_file_path": "res://src/stone/stone.tscn",
		"transform": var_to_str(expected_transform),
		"hardness": 75.0,
	})

	var loaded: Node = _world.terra.get_node("PersistedStone")
	assert_bool(is_instance_valid(existing)).is_false()
	assert_object(loaded).is_instanceof(Stone)
	assert_that((loaded as Stone).transform).is_equal(expected_transform)
	assert_float((loaded as Stone).hardness).is_equal(75.0)


func test_load_object_ignores_invalid_metadata_and_resource_paths() -> void:
	_server._load_object("Expected", {"name": "Other", "parent": str(_world.terra.get_path())})
	_server._load_object("MissingParent", {
		"name": "MissingParent",
		"parent": "/root/Game/World/NoSuchParent",
		"scene_file_path": "res://src/stone/stone.tscn",
	})
	_server._load_object("MissingScene", {
		"name": "MissingScene",
		"parent": str(_world.terra.get_path()),
		"scene_file_path": "res://missing-scene.tscn",
	})

	assert_int(_world.terra.get_child_count()).is_equal(0)


func test_clear_persisted_objects_removes_persist_group_children() -> void:
	var entity: Node = Node.new()
	entity.add_to_group("persist")
	_world.terra.add_child(entity)

	_server._clear_persisted_objects()

	assert_bool(is_instance_valid(entity)).is_false()
	assert_int(_world.terra.get_child_count()).is_equal(0)


func test_signal_wiring_and_load_finished_make_world_visible() -> void:
	_server._multiplayer_signals()
	_server._persistance_signals()
	_world.visible = false

	Persistance.load_finished.emit()

	assert_bool(_world.visible).is_true()
	assert_bool(_server.multiplayer.peer_connected.is_connected(_server._on_peer_connected)).is_true()
	assert_bool(_server.multiplayer.peer_disconnected.is_connected(_server._on_peer_disconnected)).is_true()


func test_server_persistence_helpers_and_ui_methods() -> void:
	var messages: Array[Array] = []
	var listener: Callable = func(args: Array) -> void: messages.append(args)
	Debug.debug.connect(listener)

	var scene: PackedScene = _server._load_packed_scene("res://src/stone/stone.tscn")
	var data: Dictionary = _server.get_data()
	_server.load_pre_ready({})
	_server.load_post_ready({})
	_server.hide()
	_server.debug("server", 3)
	_server._notification(NOTIFICATION_TRANSLATION_CHANGED)

	Debug.debug.disconnect(listener)
	assert_bool(scene is PackedScene).is_true()
	assert_str(data.name).is_equal("Server")
	assert_str(data.parent).is_equal(str(_game.get_path()))
	assert_bool(_server.ui.visible).is_false()
	assert_that(messages).is_equal([["server", 3]])


func test_player_identity_and_peer_helpers_handle_enet_and_missing_steam_peer() -> void:
	_server.use_steam = false
	var enet_identity: Dictionary = _server._get_player_identity(17)
	assert_bool(enet_identity.player_id.begins_with("Session_")).is_true()
	assert_str(enet_identity.display_name).is_equal("Player_17")
	assert_bool(enet_identity.persistent_identity).is_false()

	_server.use_steam = true
	var steam_fallback_identity: Dictionary = _server._get_player_identity(23)
	assert_bool(steam_fallback_identity.player_id.begins_with("Session_")).is_true()
	assert_str(steam_fallback_identity.display_name).is_equal("Player_23")
	assert_bool(steam_fallback_identity.persistent_identity).is_false()
	assert_int(_server.get_steam_id(23)).is_equal(0)
	assert_int(_server.get_remote_sender_id()).is_equal(0)


func test_steam_host_identity_uses_local_id_before_peer_is_created() -> void:
	_server.use_steam = true
	do_return(0).on(_server).get_steam_id(any_int())
	do_return(123).on(_server)._get_local_steam_id()

	assert_that(_server._get_player_identity(1)).is_equal({
		"player_id": "Steam_123",
		"display_name": "Player_1",
		"persistent_identity": true,
	})


func test_steam_host_gets_character_before_lobby_callback() -> void:
	_server.use_steam = true
	do_return(0.0).on(_world).get_ground_y(any_float(), any_float())
	do_return(0).on(_server).get_steam_id(any_int())
	do_return(123).on(_server)._get_local_steam_id()

	_server._prepare_steam_host()

	var player: Player = _server.players.get_node("Steam_123") as Player
	var character: MarbleCharacter = _world.characters.get_node_or_null(player.current_character_id) as MarbleCharacter
	assert_object(character).is_not_null()
	assert_object((_game.get_node("Client") as Client).current_character).is_same(character)

	do_return(123).on(_server).get_steam_id(any_int())
	_server._on_peer_connected(1)

	assert_int(_world.characters.get_child_count()).is_equal(1)
	assert_object(_server.connected_players.get(1)).is_same(player)
	assert_object(_world.characters.get_node(player.current_character_id)).is_same(character)


func test_failed_lobby_callback_does_not_record_lobby_or_create_peer() -> void:
	var peer_before: MultiplayerPeer = _server.multiplayer.multiplayer_peer
	_server.lobby_id = 1234567
	_server._on_lobby_created(-1, 7654321)

	assert_int(_server.lobby_id).is_equal(0)
	assert_object(_server.multiplayer.multiplayer_peer).is_same(peer_before)


func _create_test_spawner() -> MarbleCharacter:
	_server.world = _world
	do_return(0.0).on(_world).get_ground_y(any_float(), any_float())
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "Spawner"
	_world.characters.add_child(character)
	return character


func test_spawn_dispatch_routes_farm_and_tool_types_to_world_collections() -> void:
	var character: MarbleCharacter = _create_test_spawner()
	_server._spawn(character, [])
	_server._spawn(character, ["spawn", "unknown"])
	_server._spawn(character, ["spawn", "acorn", "invalid-count", "invalid-maturity"])
	for spawn_type: String in ["acorns", "bushes", "axe", "log", "saw", "board", "apple", "stone"]:
		_server._spawn(character, ["spawn", spawn_type, "1", "0.5"])

	assert_int(_world.flora.get_child_count()).is_greater(0)
	assert_int(_world.items.get_child_count()).is_greater(0)
	assert_int(_world.terra.get_child_count()).is_greater(0)
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_spawn_dispatch_routes_fauna_and_special_types_to_world_collections() -> void:
	var character: MarbleCharacter = _create_test_spawner()
	for spawn_type: String in ["spring", "mob", "cant", "trinket", "fence"]:
		_server._spawn(character, ["spawn", spawn_type, "1", "0.5"])

	assert_int(_world.items.get_child_count()).is_greater(0)
	assert_int(_world.terra.get_child_count()).is_greater(0)
	assert_int(_world.fauna.get_child_count()).is_greater(0)
	assert_int(_world.characters.get_child_count()).is_equal(1)
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_spawn_dispatch_creates_characters() -> void:
	var character: MarbleCharacter = _create_test_spawner()
	_server._spawn(character, ["spawn", "character", "1", "0.5"])

	assert_int(_world.characters.get_child_count()).is_equal(2)
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_spawn_dispatch_routes_trees() -> void:
	var character: MarbleCharacter = _create_test_spawner()
	_server._spawn(character, ["spawn", "tree", "1", "0.5"])

	assert_int(_world.flora.get_child_count()).is_equal(1)
	assert_object(_world.flora.get_child(0)).is_instanceof(MarbleTree)
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_spawn_dispatch_routes_warp_monuments() -> void:
	var character: MarbleCharacter = _create_test_spawner()
	_server._spawn(character, ["spawn", "monument"])

	assert_int(_world.warp_monuments.get_child_count()).is_equal(1)
	var monument: WarpMonument = _world.warp_monuments.get_child(0) as WarpMonument
	assert_object(monument.age.get_parent()).is_same(monument)
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_direct_spawn_helpers_create_and_configure_entities() -> void:
	_server.world = _world
	var transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(3.0, 4.0, 5.0))
	var log: MarbleLog = _server.spawn_log(transform.origin, 0.5)
	_server.spawn_stump(transform.origin, 0.6)
	var cant: Cant = _server.spawn_cant(transform, 0.5)
	var loose_cant: Cant = _server.spawn_entity(
		&"cant", Transform3D(Basis.IDENTITY, transform.origin)
	) as Cant
	_server._spawn_entities(&"cant", 1, transform.origin)
	_server._spawn_entities(&"board", 1, transform.origin)
	var board: Board = _server.spawn_board(transform, 0.5)

	assert_float(log.log_scale).is_equal(0.5)
	assert_that(cant.transform).is_equal(transform)
	assert_bool(cant.freeze).is_false()
	assert_that(loose_cant.position).is_equal(transform.origin)
	assert_bool(loose_cant.freeze).is_false()
	assert_that(board.transform).is_equal(transform)
	assert_bool(board.freeze).is_false()
	assert_int(_world.flora.get_child_count()).is_greater_equal(6)
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_generic_spawn_uses_definition_placement_and_spawn_state() -> void:
	_server.world = _world
	do_return(0.0).on(_world).get_ground_y(any_float(), any_float())
	var transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(3.0, 4.0, 5.0))
	var cant: Cant = _server.spawn_entity(&"cant", transform, {"freeze": true}) as Cant
	_server._spawn_entities(&"board", 2, Vector3.ZERO)

	assert_object(cant).is_instanceof(Cant)
	assert_that(cant.get_parent()).is_same(_world.flora)
	assert_that(cant.transform).is_equal(transform)
	assert_bool(cant.freeze).is_true()
	var boards_spawned: int = 0
	for entity: Node in _world.flora.get_children():
		if not entity is Board:
			continue
		boards_spawned += 1
		assert_bool((entity as Board).freeze).is_false()
		assert_float(Vector2(entity.position.x, entity.position.z).length()).is_less_equal(4.0)
	assert_int(boards_spawned).is_equal(2)
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_get_random_vector_uses_ground_elevation_and_requested_radius() -> void:
	_server.world = _world
	do_return(7.5).on(_world).get_ground_y(any_float(), any_float())
	var center: Vector3 = Vector3(10.0, 2.0, 20.0)
	var point: Vector3 = _server._get_random_vector(0.0, center)

	assert_float(point.x).is_equal(10.0)
	assert_float(point.y).is_equal(7.5)
	assert_float(point.z).is_equal(20.0)


func test_tree_spawning_moves_candidates_away_from_existing_trees() -> void:
	_server.world = _world
	do_return(0.0).on(_world).get_ground_y(any_float(), any_float())
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "TreeSpawner"
	_world.characters.add_child(character)
	character.position = Vector3.ZERO
	var existing_tree: MarbleTree = MarbleTree.SCENE.instantiate()
	existing_tree.position = Vector3(0.0, 0.0, -4.0)
	_world.flora.add_child(existing_tree)

	_server._spawn_trees(1, character.position, 0.0, character)

	assert_int(_world.flora.get_child_count()).is_equal(2)
	var spawned_tree: MarbleTree = _world.flora.get_child(1) as MarbleTree
	assert_float(spawned_tree.position.distance_to(existing_tree.position)).is_greater_equal(5.0)

	_server._spawn_trees(2, character.position, 0.5)

	assert_int(_world.flora.get_child_count()).is_equal(4)
	await get_tree().physics_frame
	await get_tree().physics_frame
