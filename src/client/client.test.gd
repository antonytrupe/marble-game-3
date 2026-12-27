# GdUnit generated TestSuite
class_name ClientTest
extends GdUnitTestSuite

@warning_ignore('unused_parameter')
@warning_ignore('return_value_discarded')

class TestableClient extends Client:
	var steam_running: bool = true
	var requested_lobbies: Array[int] = []
	var left_lobbies: Array[int] = []
	var connected_lobbies: Array[int] = []
	var resolved_lobbies: Array[int] = []
	var disconnect_count: int = 0
	var lobby_owner: int = 123
	var peer_connection_error: Error = OK

	func _ready() -> void:
		pass

	func _is_steam_running() -> bool:
		return steam_running

	func _request_steam_lobby_join(target_lobby_id: int) -> void:
		requested_lobbies.append(target_lobby_id)

	func _leave_steam_lobby(target_lobby_id: int) -> void:
		left_lobbies.append(target_lobby_id)

	func _disconnect_multiplayer_peer() -> void:
		disconnect_count += 1

	func _get_steam_lobby_owner(target_lobby_id: int) -> int:
		resolved_lobbies.append(target_lobby_id)
		return lobby_owner

	func _connect_peer_to_lobby(target_lobby_id: int) -> Error:
		connected_lobbies.append(target_lobby_id)
		return peer_connection_error


class TargetCharacterRayCast extends CharacterRayCast:
	var target: Object

	func get_target() -> Object:
		return target


var client: Client
var first_character: MarbleCharacter
var second_character: MarbleCharacter
var _game: Node


func before_test() -> void:
	_game = Node.new()
	_game.name = "Game"
	client = TestableClient.new()
	client.name = "Client"
	_game.add_child(client)
	client.owner = _game
	_add_unique_child(client, "ChatInput", TextEdit.new())
	var chat_window: MarbleWindow = _add_unique_child(client, "ChatWindow", MarbleWindow.new())
	chat_window.visible = false
	var health_panel: PanelContainer = _add_unique_child(
		client, "HealthPanel", PanelContainer.new()
	) as PanelContainer
	var health_layout: VBoxContainer = _add_unique_child(
		health_panel, "HealthLayout", VBoxContainer.new()
	) as VBoxContainer
	_add_unique_child(health_layout, "HealthLabel", Label.new())
	_add_unique_child(health_layout, "HealthFeedback", Label.new())
	_add_unique_child(health_layout, "HealthVisibilityToggle", CheckButton.new())
	var settings_window: MarbleWindow = _add_unique_child(
		_game, "SettingsWindow", MarbleWindow.new()
	) as MarbleWindow
	var settings_content: VBoxContainer = _add_unique_child(
		settings_window, "SettingsContent", VBoxContainer.new()
	) as VBoxContainer
	_add_unique_child(settings_content, "ShowAllHealthIndicators", CheckButton.new())
	_add_unique_child(client, "MarbleActionsWindow", load("res://src/actions_ui/marble_actions.tscn").instantiate())
	_add_unique_child(client, "CrossHairs", ColorRect.new())
	var world: World = World.new()
	world.name = "World"
	for child_name: String in ["Characters", "Flora", "Fauna", "Terra", "WarpMonuments", "Items"]:
		_add_unique_child(world, child_name, Node3D.new())
	_game.add_child(world)
	world.owner = _game
	var server: Server = Server.new()
	server.name = "Server"
	_add_unique_child(server, "UI", Control.new())
	_add_unique_child(server, "Players")
	_game.add_child(server)
	server.owner = _game
	var main_menu: MarbleWindow = MarbleWindow.new()
	main_menu.name = "MainMenu"
	_game.add_child(main_menu)
	main_menu.owner = _game
	get_tree().root.add_child(_game)
	first_character = auto_free(MarbleCharacter.get_scene().instantiate())
	first_character.name = "FirstCharacter"
	add_child(first_character)
	second_character = auto_free(MarbleCharacter.get_scene().instantiate())
	second_character.name = "SecondCharacter"
	add_child(second_character)


func after_test() -> void:
	for action: String in [
		"command", "chat", "chat_last", "escape", "interact_right", "interact_left",
		"jump", "fly", "right", "sprint",
	]:
		Input.action_release(action)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(client):
		client._settings_dirty = false
	if is_instance_valid(_game):
		get_tree().root.remove_child(_game)
		_game.free()
	await get_tree().process_frame


func _add_unique_child(parent: Node, child_name: String, child: Node = null) -> Node:
	if child == null:
		child = Node.new()
	child.name = child_name
	child.unique_name_in_owner = true
	parent.add_child(child)
	child.owner = parent
	return child


func _setup_input_controls() -> void:
	client.chat_window.visible = false


func test_camera_state_is_saved_and_restored_per_character() -> void:
	var settings: ConfigFile = client._client_settings
	client.set_client_setting("general", "language", "en")
	var first_pivot: Transform3D = Transform3D(Basis.from_euler(Vector3(0.4, 0.7, 0.0)), Vector3(1, 2, 3))
	var first_camera: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.5, 0.25, 4))
	var second_pivot: Transform3D = Transform3D(Basis.from_euler(Vector3(-0.2, 0.1, 0.0)), Vector3(4, 5, 6))
	var second_camera: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, 0, 6))
	first_character.camera_pivot.transform = first_pivot
	first_character.camera.transform = first_camera
	second_character.camera_pivot.transform = second_pivot
	second_character.camera.transform = second_camera

	client._store_camera_state(settings, first_character)
	client._store_camera_state(settings, second_character)
	first_character.camera_pivot.transform = Transform3D.IDENTITY
	first_character.camera.transform = Transform3D.IDENTITY
	second_character.camera_pivot.transform = Transform3D.IDENTITY
	second_character.camera.transform = Transform3D.IDENTITY

	client._restore_camera_state(settings, first_character)
	client._restore_camera_state(settings, second_character)

	assert_that(first_character.camera_pivot.transform).is_equal(first_pivot)
	assert_that(first_character.camera.transform).is_equal(first_camera)
	assert_that(second_character.camera_pivot.transform).is_equal(second_pivot)
	assert_that(second_character.camera.transform).is_equal(second_camera)
	assert_str(client.get_client_setting("general", "language")).is_equal("en")


func test_queue_settings_save_stores_camera_state_and_starts_timer() -> void:
	var timer: Timer = auto_free(Timer.new())
	add_child(timer)
	client._settings_save_timer = timer
	client.current_character = first_character
	var expected_pivot: Transform3D = Transform3D(Basis.from_euler(Vector3(0.2, 0.4, 0.0)), Vector3(1, 2, 3))
	var expected_camera: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.5, 0.25, 4))
	first_character.camera_pivot.transform = expected_pivot
	first_character.camera.transform = expected_camera

	client._queue_settings_save()

	assert_bool(client._settings_dirty).is_true()
	assert_bool(timer.is_stopped()).is_false()
	assert_that(client.get_client_setting("camera.FirstCharacter", "camera_pivot_transform")).is_equal(expected_pivot)
	assert_that(client.get_client_setting("camera.FirstCharacter", "camera_transform")).is_equal(expected_camera)


func test_queue_settings_save_does_nothing_without_current_character() -> void:
	client._queue_settings_save()

	assert_bool(client._settings_dirty).is_false()


func test_restore_camera_state_ignores_invalid_transform_values() -> void:
	var settings: ConfigFile = ConfigFile.new()
	var original_pivot: Transform3D = first_character.camera_pivot.transform
	var expected_camera: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.5, 0.25, 4))
	settings.set_value("camera.FirstCharacter", "camera_pivot_transform", Vector3.ONE)
	settings.set_value("camera.FirstCharacter", "camera_transform", expected_camera)

	client._restore_camera_state(settings, first_character)

	assert_that(first_character.camera_pivot.transform).is_equal(original_pivot)
	assert_that(first_character.camera.transform).is_equal(expected_camera)


func test_debug_forwards_arguments_to_debug_signal() -> void:
	var received: Array[Array] = []
	var listener: Callable = func(args: Array) -> void: received.append(args)
	Debug.debug.connect(listener)

	client.debug("client", 7)

	Debug.debug.disconnect(listener)
	assert_that(received).is_equal([["client", 7]])


func test_is_server_matches_multiplayer_role() -> void:
	assert_that(client.is_server()).is_equal(client.multiplayer.is_server())


func test_mouse_motion_without_a_pressed_button_releases_mouse_capture() -> void:
	client.current_character = first_character
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	client._input(InputEventMouseMotion.new())

	assert_int(Input.mouse_mode).is_equal(Input.MOUSE_MODE_VISIBLE)


func test_mouse_motion_without_current_character_is_ignored() -> void:
	client._input(InputEventMouseMotion.new())

	assert_that(client.current_character).is_null()


func test_escape_toggles_menu_and_crosshairs() -> void:
	_setup_input_controls()
	client.main_menu.visible = false
	client.crosshairs.visible = true
	Input.action_press("escape")

	client._unhandled_input(InputEventKey.new())

	assert_bool(client.main_menu.visible).is_true()
	assert_bool(client.crosshairs.visible).is_false()


func test_command_action_opens_and_closes_chat_with_slash_prefix() -> void:
	_setup_input_controls()
	Input.action_press("command")

	client._unhandled_input(InputEventKey.new())

	assert_bool(client.chat_window.visible).is_true()
	assert_str(client.chat_text_edit.text).is_equal("/")
	assert_int(client.chat_text_edit.get_caret_column()).is_equal(1)

	Input.action_release("command")
	await get_tree().process_frame
	Input.action_press("command")
	client._unhandled_input(InputEventKey.new())

	assert_bool(client.chat_window.visible).is_false()
	assert_bool(client.chat_text_edit.has_focus()).is_false()


func test_chat_last_restores_the_last_message_when_chat_is_closed() -> void:
	_setup_input_controls()
	client.last_chat_message = "previous message"
	Input.action_press("chat_last")

	client._unhandled_input(InputEventKey.new())

	assert_bool(client.chat_window.visible).is_true()
	assert_str(client.chat_text_edit.text).is_equal("previous message")
	assert_int(client.chat_text_edit.get_caret_column()).is_equal("previous message".length())


func test_unhandled_input_dispatches_interactions_movement_jump_and_fly() -> void:
	var character: MarbleCharacter = mock(MarbleCharacter)
	client.current_character = character
	client.chat_window = auto_free(MarbleWindow.new())
	client.chat_window.visible = false
	Input.action_press("interact_right")
	Input.action_press("interact_left")
	Input.action_press("jump")
	Input.action_press("fly")
	Input.action_press("right")
	Input.action_press("sprint")

	client._unhandled_input(InputEventKey.new())

	verify(character).interact(MarbleCharacter.INTERACT.RIGHT)
	verify(character).interact(MarbleCharacter.INTERACT.LEFT)
	verify(character).server_jump()
	verify(character).server_fly()
	verify(character).server_set_mode(MarbleCharacter.MODE.HUSTLE)
	verify(character).server_move(Vector2.RIGHT)


func test_unhandled_input_skips_character_actions_while_chat_is_visible() -> void:
	var character: MarbleCharacter = mock(MarbleCharacter)
	client.current_character = character
	client.chat_window = auto_free(MarbleWindow.new())
	client.chat_window.visible = true
	Input.action_press("jump")

	client._unhandled_input(InputEventKey.new())

	verify(character, 0).server_jump()
	verify(character, 0).server_move(Vector2.ZERO)


func test_unhandled_input_chat_action_opens_chat_and_chat_last_does_not_replace_open_text() -> void:
	_setup_input_controls()
	Input.action_press("chat")
	client._unhandled_input(InputEventKey.new())
	assert_bool(client.chat_window.visible).is_true()

	Input.action_release("chat")
	await get_tree().process_frame
	client.chat_text_edit.text = "draft"
	Input.action_press("chat_last")
	client._unhandled_input(InputEventKey.new())

	assert_str(client.chat_text_edit.text).is_equal("draft")


func test_chat_action_sends_and_remembers_message_when_chat_closes() -> void:
	var server: Server = mock(Server)
	server.name = "MockServer"
	_add_unique_child(server, "UI", Control.new())
	_add_unique_child(server, "Players")
	_game.add_child(server)
	server.owner = _game
	client.server = server
	client.chat_window.visible = true
	client.chat_text_edit.text = "hello"
	Input.action_press("chat")

	client._unhandled_input(InputEventKey.new())

	assert_bool(client.chat_window.visible).is_false()
	assert_str(client.last_chat_message).is_equal("hello")
	assert_str(client.chat_text_edit.text).is_empty()
	verify(server).chat.rpc_id(1, "hello")

	Input.action_release("chat")
	await get_tree().process_frame
	client.chat_window.visible = true
	Input.action_press("chat")
	client._unhandled_input(InputEventKey.new())

	assert_str(client.last_chat_message).is_equal("hello")
	verify(server).chat.rpc_id(1, "")


func test_set_current_character_restores_camera_and_emits_update_signal() -> void:
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "SelectedCharacter"
	client.world.characters.add_child(character)
	client.visible = false
	client.crosshairs.visible = false
	var expected_pivot: Transform3D = Transform3D(Basis.from_euler(Vector3(0.3, 0.6, 0.0)), Vector3(1, 2, 3))
	var expected_camera: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.5, 0.25, 4))
	var section: String = "camera.SelectedCharacter"
	client._client_settings.set_value(section, "camera_pivot_transform", expected_pivot)
	client._client_settings.set_value(section, "camera_transform", expected_camera)
	var updated: Array[MarbleCharacter] = []
	var listener: Callable = func(selected: MarbleCharacter) -> void: updated.append(selected)
	client.current_character_updated.connect(listener)
	var notices: Array[Array] = []
	var info_listener: Callable = func(message: Array) -> void: notices.append(message)
	Debug.info.connect(info_listener)

	client.set_current_character(character.name)

	client.current_character_updated.disconnect(listener)
	Debug.info.disconnect(info_listener)
	assert_that(client.current_character).is_same(character)
	assert_bool(client.visible).is_true()
	assert_bool(client.crosshairs.visible).is_true()
	assert_bool(character.camera.current).is_true()
	assert_that(character.camera_pivot.transform).is_equal(expected_pivot)
	assert_that(character.camera.transform).is_equal(expected_camera)
	assert_that(updated).is_equal([character])
	assert_that(notices).is_equal([[
		"Active camera set for current character: SelectedCharacter",
	]])


func test_set_current_character_uses_default_camera_position_without_saved_settings() -> void:
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "NewCharacter"
	client.world.characters.add_child(character)
	client._client_settings.clear()

	client.set_current_character(character.name)

	assert_that(character.camera.position).is_equal(Vector3(0, 0, 4))


func test_health_feedback_reports_damage_healing_and_defeat_without_duplicate_updates() -> void:
	client.current_character = first_character
	var health_changes: Array[Vector2] = []
	first_character.health_changed.connect(func(previous: float, current: float) -> void:
		health_changes.append(Vector2(previous, current))
	)

	first_character.health = 75.0
	assert_str((client.get_node("HealthPanel/HealthLayout/HealthLabel") as Label).text).is_equal(
		"HP: 75 / 100"
	)
	var feedback: Label = client.get_node("HealthPanel/HealthLayout/HealthFeedback") as Label
	assert_bool(feedback.visible).is_true()
	assert_str(feedback.text).is_equal("Damage received: 25 damage | HP 75 / 100")
	first_character.health = 75.0
	assert_int(health_changes.size()).is_equal(1)
	assert_str(feedback.text).is_equal("Damage received: 25 damage | HP 75 / 100")

	first_character.health = 90.0
	assert_str(feedback.text).is_equal("Healing received: +15 HP | HP 90 / 100")
	first_character.health = 0.0
	assert_str(feedback.text).is_equal("DEFEATED! 90 damage | HP 0 / 100")
	assert_str((client.get_node("HealthPanel/HealthLayout/HealthLabel") as Label).text).is_equal(
		"DEFEATED | HP: 0 / 100"
	)
	first_character._update_health_indicator_visibility()
	assert_bool(first_character.health_indicator.visible).is_true()


func test_current_health_display_refreshes_when_maximum_health_changes() -> void:
	client.current_character = first_character
	first_character.max_health = 150.0

	assert_str((client.get_node("HealthPanel/HealthLayout/HealthLabel") as Label).text).is_equal(
		"HP: 100 / 150"
	)


func test_targeted_character_health_is_visible_and_feedback_says_damage_dealt() -> void:
	client.current_character = first_character
	var target_raycast: TargetCharacterRayCast = auto_free(TargetCharacterRayCast.new())
	target_raycast.target = second_character
	first_character.raycast = target_raycast

	assert_bool(client.should_show_health_indicator(second_character)).is_true()
	client._on_character_health_changed(second_character, 100.0, 84.0)
	var feedback: Label = client.get_node("HealthPanel/HealthLayout/HealthFeedback") as Label
	assert_str(feedback.text).is_equal("Damage dealt: 16 damage | HP 84 / 100")

	target_raycast.target = null
	assert_bool(client.should_show_health_indicator(second_character)).is_false()
	client._on_health_visibility_toggled(true)
	assert_bool(client.should_show_health_indicator(second_character)).is_true()
	assert_that(client.get_client_setting("general", "show_all_health_indicators")).is_true()
	assert_bool(client._health_visibility_toggle().button_pressed).is_true()
	assert_bool(client._hud_health_visibility_toggle().button_pressed).is_true()


func test_set_current_character_waits_for_character_to_spawn() -> void:
	var character: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	character.name = "DelayedCharacter"
	var updated: Array[MarbleCharacter] = []
	var listener: Callable = func(selected: MarbleCharacter) -> void: updated.append(selected)
	client.current_character_updated.connect(listener)

	client.set_current_character(character.name)
	assert_that(client.current_character).is_null()
	client.world.characters.add_child(character)
	await get_tree().process_frame

	client.current_character_updated.disconnect(listener)
	assert_that(client.current_character).is_same(character)
	assert_bool(character.camera.current).is_true()
	assert_that(updated).is_equal([character])


func test_steam_signals_connect_lobby_joined_handler() -> void:
	var was_connected: bool = Steam.lobby_joined.is_connected(client._on_lobby_joined)
	client._steam_signals()
	client._steam_signals()

	assert_bool(Steam.lobby_joined.is_connected(client._on_lobby_joined)).is_true()
	if not was_connected:
		Steam.lobby_joined.disconnect(client._on_lobby_joined)


func test_joining_friend_leaves_current_lobby_and_connects_to_target() -> void:
	var test_client: TestableClient = client as TestableClient
	client.lobby_id = 456
	client.current_character = first_character
	var statuses: Array[Dictionary] = []
	client.lobby_join_status_changed.connect(
		func(message: String, is_error: bool) -> void:
			statuses.append({"message": message, "is_error": is_error})
	)

	assert_bool(client.join_lobby(1234, "Alice")).is_true()
	assert_that(test_client.left_lobbies).is_equal([456])
	assert_int(test_client.disconnect_count).is_equal(1)
	assert_that(test_client.requested_lobbies).is_equal([1234])
	assert_int(client.lobby_id).is_equal(0)
	assert_that(client.current_character).is_null()

	client._on_lobby_joined(1234, 0, false, Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS)

	assert_that(test_client.connected_lobbies).is_equal([1234])
	assert_that(test_client.resolved_lobbies).is_equal([1234])
	assert_int(client.lobby_id).is_equal(1234)
	assert_int(client._pending_lobby_id).is_equal(0)
	assert_bool(statuses.back().is_error).is_false()


func test_unavailable_lobby_is_rejected_without_leaving_current_session() -> void:
	var test_client: TestableClient = client as TestableClient
	client.lobby_id = 456
	var statuses: Array[Dictionary] = []
	client.lobby_join_status_changed.connect(
		func(message: String, is_error: bool) -> void:
			statuses.append({"message": message, "is_error": is_error})
	)

	assert_bool(client.join_lobby(0, "Alice")).is_false()

	assert_that(test_client.requested_lobbies).is_empty()
	assert_that(test_client.left_lobbies).is_empty()
	assert_int(client.lobby_id).is_equal(456)
	assert_bool(statuses.back().is_error).is_true()
	assert_str(statuses.back().message).contains("not available")


func test_failed_lobby_callback_returns_to_menu_with_clear_feedback() -> void:
	var test_client: TestableClient = client as TestableClient
	client.main_menu.visible = false
	client.visible = true
	client.world.visible = true
	var statuses: Array[Dictionary] = []
	client.lobby_join_status_changed.connect(
		func(message: String, is_error: bool) -> void:
			statuses.append({"message": message, "is_error": is_error})
	)

	client.join_lobby(1234, "Alice")
	client._on_lobby_joined(1234, 0, false, 4)

	assert_int(client.lobby_id).is_equal(0)
	assert_int(client._pending_lobby_id).is_equal(0)
	assert_bool(client.main_menu.visible).is_true()
	assert_bool(client.visible).is_false()
	assert_bool(client.world.visible).is_false()
	assert_bool(statuses.back().is_error).is_true()
	assert_str(statuses.back().message).contains("full")
	assert_that(test_client.connected_lobbies).is_empty()


func test_peer_setup_failure_leaves_joined_lobby_and_reports_error() -> void:
	var test_client: TestableClient = client as TestableClient
	test_client.peer_connection_error = ERR_CANT_CONNECT
	var statuses: Array[Dictionary] = []
	client.lobby_join_status_changed.connect(
		func(message: String, is_error: bool) -> void:
			statuses.append({"message": message, "is_error": is_error})
	)

	client.join_lobby(1234, "Alice")
	client._on_lobby_joined(1234, 0, false, Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS)

	assert_int(client.lobby_id).is_equal(0)
	assert_int(client._pending_lobby_id).is_equal(0)
	assert_that(test_client.left_lobbies).is_equal([1234])
	assert_bool(statuses.back().is_error).is_true()
	assert_str(statuses.back().message).contains("Could not connect")


func test_join_timeout_clears_pending_state_and_late_success_is_left() -> void:
	var test_client: TestableClient = client as TestableClient
	var statuses: Array[Dictionary] = []
	client.lobby_join_status_changed.connect(
		func(message: String, is_error: bool) -> void:
			statuses.append({"message": message, "is_error": is_error})
	)

	client.join_lobby(1234, "Alice")
	client._on_lobby_join_timeout()
	client._on_lobby_joined(1234, 0, false, Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS)

	assert_int(client._pending_lobby_id).is_equal(0)
	assert_int(client.lobby_id).is_equal(0)
	assert_that(test_client.connected_lobbies).is_empty()
	assert_that(test_client.left_lobbies).is_equal([1234])
	assert_bool(statuses.back().is_error).is_true()
	assert_str(statuses.back().message).contains("did not respond")


func test_repeated_lobby_join_attempts_do_not_issue_duplicate_requests() -> void:
	var test_client: TestableClient = client as TestableClient
	var statuses: Array[Dictionary] = []
	client.lobby_join_status_changed.connect(
		func(message: String, is_error: bool) -> void:
			statuses.append({"message": message, "is_error": is_error})
	)

	assert_bool(client.join_lobby(1234, "Alice")).is_true()
	assert_bool(client.join_lobby(5678, "Bob")).is_false()

	assert_that(test_client.requested_lobbies).is_equal([1234])
	assert_int(client._pending_lobby_id).is_equal(1234)
	assert_bool(statuses.back().is_error).is_true()
	assert_str(statuses.back().message).contains("already in progress")


func test_notification_ignores_unrelated_notifications_and_saves_on_close_request() -> void:
	client._notification(NOTIFICATION_TRANSLATION_CHANGED)
	client._notification(NOTIFICATION_WM_CLOSE_REQUEST)

	assert_bool(client._settings_dirty).is_false()


func test_connecting_to_server_keeps_world_hidden_until_character_is_ready() -> void:
	var server: Server = mock(Server)
	client.server = server
	client.main_menu.visible = true
	client.visible = false
	client.world.visible = false
	client.crosshairs.visible = false

	client._on_connected_to_server()

	assert_bool(client.main_menu.visible).is_false()
	assert_bool(client.visible).is_true()
	assert_bool(client.world.visible).is_false()
	assert_bool(client.crosshairs.visible).is_true()
	verify(server).request_current_character.rpc_id(1)


func test_setting_current_character_reveals_world_after_character_is_ready() -> void:
	first_character.reparent(client.world.characters)
	client.world.visible = false

	await client.set_current_character(first_character.name)

	assert_bool(client.world.visible).is_true()
	assert_object(client.current_character).is_same(first_character)


func test_server_disconnected_leaves_lobby_and_returns_to_menu() -> void:
	client.main_menu.visible = false
	client.visible = true
	client.world.visible = true

	client._server_disconnected()

	assert_bool(client.main_menu.visible).is_true()
	assert_bool(client.visible).is_false()
	assert_bool(client.world.visible).is_false()
	assert_int(Input.mouse_mode).is_equal(Input.MOUSE_MODE_VISIBLE)


func test_camera_settings_section_uses_character_name() -> void:
	assert_str(client._camera_settings_section(first_character)).is_equal("camera.FirstCharacter")


func test_get_client_setting_returns_default_for_missing_key() -> void:
	assert_that(client.get_client_setting("missing", "key", "fallback")).is_equal("fallback")


func test_restore_camera_state_leaves_transforms_unchanged_when_keys_are_missing() -> void:
	var original_pivot: Transform3D = first_character.camera_pivot.transform
	var original_camera: Transform3D = first_character.camera.transform

	client._restore_camera_state(ConfigFile.new(), first_character)

	assert_that(first_character.camera_pivot.transform).is_equal(original_pivot)
	assert_that(first_character.camera.transform).is_equal(original_camera)


func test_marking_settings_dirty_starts_timer_when_available() -> void:
	var timer: Timer = auto_free(Timer.new())
	add_child(timer)
	client._settings_save_timer = timer

	client._mark_client_settings_dirty()

	assert_bool(client._settings_dirty).is_true()
	assert_bool(timer.is_stopped()).is_false()


func test_marking_settings_dirty_without_timer_is_safe() -> void:
	client._mark_client_settings_dirty()

	assert_bool(client._settings_dirty).is_true()


func test_save_client_settings_does_nothing_when_settings_are_clean() -> void:
	client._save_client_settings()

	assert_bool(client._settings_dirty).is_false()


func test_action_failure_is_stored_in_queue_row_deduplicated_and_cleared() -> void:
	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT,
		null,
		Callable(self, "_dummy_action"),
		null,
		Callable(),
		null,
		Callable()
	)
	first_character.actions = [action]
	client.current_character = first_character
	var failure_state: Dictionary = {
		"action_label": "Chop Oak",
		"goal_label": "Oak",
		"message": "Move closer and retry.",
		"failure_type": Action.FAILURE_TYPE_TEMPORARY,
		"reason": Action.REASON_OUT_OF_RANGE,
	}
	client.update_action_feedback("queued-action", 0, failure_state)
	var blink_tween: Tween = client.actions._failure_blink_tween
	client.update_action_feedback("queued-action", 0, failure_state)

	assert_that(client.actions._failure_blink_tween).is_same(blink_tween)
	assert_that(action.failure_state).is_equal(failure_state)
	var row: ActionHRow = client.actions.list.get_child(0)
	assert_bool(row.failure.visible).is_true()
	assert_str(row.label.text).is_equal("_dummy_action")
	assert_str(row.failure.text).is_equal("Move closer and retry.")

	client.update_action_feedback("queued-action", 0, {})
	assert_that(action.failure_state).is_empty()
	assert_bool((client.actions.list.get_child(0) as ActionHRow).failure.visible).is_false()
	first_character.standard_action = false
	await get_tree().create_timer(0.8).timeout
	assert_that(client.actions.get_node("MarbleWindow").modulate).is_equal(Color.WHITE)


func test_remote_action_failure_is_represented_by_queue_entry() -> void:
	client.current_character = first_character
	first_character.actions.clear()
	var failure_state: Dictionary = {
		"action_label": "Chop Oak",
		"goal_label": "Oak",
		"message": "Move closer and retry.",
		"failure_type": Action.FAILURE_TYPE_TEMPORARY,
		"reason": Action.REASON_OUT_OF_RANGE,
	}
	client.update_action_feedback("remote-action", 0, failure_state)

	assert_int(first_character.actions.size()).is_equal(1)
	assert_bool(first_character.actions[0].failure_placeholder).is_true()
	assert_that(first_character.actions[0].failure_state).is_equal(failure_state)
	assert_str((client.actions.list.get_child(0) as ActionHRow).label.text).is_equal("Chop Oak")

	client.update_action_feedback("remote-action", 0, {})
	assert_that(first_character.actions).is_empty()


func _dummy_action() -> void:
	pass