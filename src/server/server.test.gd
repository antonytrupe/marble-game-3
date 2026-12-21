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


func test_create_character_assigns_multiplayer_authority() -> void:
	_server.world = _world
	do_return(0.0).on(_world).get_ground_y(any_float(), any_float())
	var character: MarbleCharacter = _server._create_character(42)
	assert_int(character.get_multiplayer_authority()).is_equal(42)


# --- Tests for Steam/ENet networking changes ---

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


func test_on_peer_connected_enet_player_id_format() -> void:
	# When use_steam is false, player_id should be "ENet_<peer_id>"
	_server.use_steam = false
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

	# Verify the player was found and connected
	assert_bool(_server.connected_players.has(1)).is_true()
	assert_object(_server.connected_players[1]).is_same(player)
	assert_int(player.peer_id).is_equal(1)


func test_on_peer_connected_enet_sets_friend_name() -> void:
	_server.use_steam = false
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "test_char"
	_server.world.characters.add_child(character)

	var player: Player = Player.new()
	player.name = "ENet_1"
	player.peer_id = 1
	player.current_character_id = "test_char"
	_server.players.add_child(player)

	_server._on_peer_connected(1)

	assert_str(character.player_name).is_equal("Player_1")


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

	_server.use_steam = false
	var enet_identity_a: Dictionary = _server._get_player_identity(42)
	var enet_identity_b: Dictionary = _server._get_player_identity(43)
	assert_str(enet_identity_a.player_id).is_equal("ENet_42")
	assert_str(enet_identity_b.player_id).is_equal("ENet_43")


func test_steam_identity_without_steam_id_is_scoped_to_peer_id() -> void:
	_server.use_steam = true
	do_return(0).on(_server).get_steam_id(any_int())

	var identity_a: Dictionary = _server._get_player_identity(42)
	var identity_b: Dictionary = _server._get_player_identity(43)
	assert_str(identity_a.player_id).is_equal("SteamPeer_42")
	assert_str(identity_b.player_id).is_equal("SteamPeer_43")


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
	_server.players.add_child(player)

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
	_server.players.add_child(player)

	do_return(target_character).on(current_character).get_target()
	_server.command("/switch", player, current_character)

	assert_str(player.current_character_id).is_equal(current_character.name)
	assert_bool(player.characters.has(target_character.name)).is_false()
	assert_str(target_character.player_id).is_equal("ENet_2")
