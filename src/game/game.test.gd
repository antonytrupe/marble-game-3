class_name GameTest
extends GdUnitTestSuite

const CLIENT_SCENE: PackedScene = preload("res://src/client/client.tscn")
const MAIN_MENU_SCENE: PackedScene = preload("res://src/window/window.tscn")


class TestableGame extends Game:
	var quit_requested: bool = false

	func _quit_tree(_tree: Object) -> void:
		quit_requested = true


class QuitRecorder extends RefCounted:
	var quit_requested: bool = false

	func quit() -> void:
		quit_requested = true


func _add_unique_child(parent: Node, child_name: String, child: Node = null) -> Node:
	if child == null:
		child = Node.new()
	child.name = child_name
	child.unique_name_in_owner = true
	parent.add_child(child)
	child.owner = parent
	return child


func _add_game_scene(game: Game) -> void:
	game.name = "Game"
	var client: Client = CLIENT_SCENE.instantiate()
	client.name = "Client"
	client.unique_name_in_owner = true
	game.add_child(client)
	client.owner = game
	var world: World = mock(World)
	world.name = "World"
	for child_name: String in ["Characters", "Flora", "Fauna", "Terra", "WarpMonuments", "Items"]:
		var child: Node3D = Node3D.new()
		child.name = child_name
		child.unique_name_in_owner = true
		world.add_child(child)
		child.owner = world
	game.add_child(world)
	world.owner = game
	var server: Server = mock(Server)
	server.name = "Server"
	_add_unique_child(server, "UI", Control.new())
	_add_unique_child(server, "Players")
	game.add_child(server)
	server.owner = game
	var main_menu: MarbleWindow = MAIN_MENU_SCENE.instantiate()
	main_menu.name = "MainMenu"
	main_menu.unique_name_in_owner = true
	game.add_child(main_menu)
	main_menu.owner = game
	get_tree().root.add_child(game)


func test_read_text_file_returns_trimmed_contents_and_empty_for_missing_file() -> void:
	var game: Game = auto_free(Game.new())
	var content: String = game.read_text_file("res://build_number.txt")

	assert_str(content).is_not_empty()
	assert_str(content).is_equal(content.strip_edges())
	assert_str(game.read_text_file("res://src/game/missing-test-file.txt")).is_empty()


func test_debug_forwards_arguments_to_debug_signal() -> void:
	var game: Game = auto_free(Game.new())
	var received: Array[Array] = []
	var listener: Callable = func(args: Array) -> void: received.append(args)
	Debug.debug.connect(listener)

	game.debug("test", 7)

	Debug.debug.disconnect(listener)
	assert_that(received).is_equal([["test", 7]])


func test_ready_disables_automatic_quit_and_reads_build_metadata() -> void:
	var game: Game = Game.new()
	var auto_accept_quit: bool = get_tree().auto_accept_quit
	_add_game_scene(game)

	assert_bool(get_tree().auto_accept_quit).is_false()
	assert_str(game.read_text_file("res://build_number.txt")).is_not_empty()
	get_tree().auto_accept_quit = auto_accept_quit
	get_tree().root.remove_child(game)
	game.free()


func test_startup_reporting_handles_both_steam_states_and_empty_versions() -> void:
	var game: Game = auto_free(Game.new())
	var messages: Array[Array] = []
	var listener: Callable = func(args: Array) -> void: messages.append(args)
	Debug.debug.connect(listener)

	game._report_steam_status(true)
	game._report_steam_status(false)
	game._report_version("Build Version: ", "42")
	game._report_version("Commit Number: ", "")

	Debug.debug.disconnect(listener)
	assert_that(messages).is_equal([
		["steam is running"],
		["steam is not running"],
		["Build Version: 42"],
	])


func test_connect_lobby_handles_invalid_and_valid_command_arguments() -> void:
	var game: Game = auto_free(Game.new())
	var client: Client = mock(Client)
	var main_menu: MarbleWindow = mock(MarbleWindow)
	game.client = client
	game.main_menu = main_menu
	main_menu.visible = true
	client.visible = false

	game._handle_connect_lobby([])
	game._handle_connect_lobby(["other", "123"])
	assert_bool(main_menu.visible).is_true()
	assert_bool(client.visible).is_false()

	game._handle_connect_lobby(["+connect_lobby", "123"])

	verify(client).join_lobby(123)
	assert_bool(main_menu.visible).is_true()
	assert_bool(client.visible).is_false()


func test_process_runs_steam_callbacks_and_non_close_notification_is_ignored() -> void:
	var game: Game = auto_free(Game.new())

	game._process(0.0)
	game._notification(NOTIFICATION_TRANSLATION_CHANGED)


func test_close_notification_requests_quit_without_closing_test_runner() -> void:
	var game: TestableGame = TestableGame.new()
	var auto_accept_quit: bool = get_tree().auto_accept_quit
	_add_game_scene(game)

	game._notification(NOTIFICATION_WM_CLOSE_REQUEST)

	assert_bool(game.quit_requested).is_true()
	get_tree().auto_accept_quit = auto_accept_quit
	get_tree().root.remove_child(game)
	game.free()


func test_quit_tree_forwards_quit_request_to_scene_tree() -> void:
	var game: Game = auto_free(Game.new())
	var tree: QuitRecorder = QuitRecorder.new()

	game._quit_tree(tree)

	assert_bool(tree.quit_requested).is_true()