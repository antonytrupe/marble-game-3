class_name MainMenuTest
extends GdUnitTestSuite


class MainMenuWithFriends extends MainMenu:
	var friends: Array = []
	var friend_lobby_is_current: bool = true
	var query_error: String = ""

	func get_friends_in_game(_request_rich_presence: bool = true) -> Array:
		_friend_query_error = query_error
		return friends

	func _friend_lobby_is_current(_friend: Dictionary) -> bool:
		return friend_lobby_is_current


func _create_menu() -> Dictionary:
	var main_menu: MainMenuWithFriends = auto_free(MainMenuWithFriends.new())
	var server: Server = mock(Server)
	var client: Client = mock(Client)
	var settings_window: MarbleWindow = auto_free(MarbleWindow.new())
	var menu_control: Control = auto_free(Control.new())
	var join_friends_container: VBoxContainer = auto_free(VBoxContainer.new())
	var friends_scroll: ScrollContainer = auto_free(ScrollContainer.new())

	main_menu.set("server", server)
	main_menu.set("client", client)
	main_menu.set("main_menu", menu_control)
	main_menu.set("join_friends_container", join_friends_container)
	main_menu.set("friends_scroll", friends_scroll)
	main_menu.set("settings_window", settings_window)
	main_menu.button_hover_style = StyleBoxFlat.new()
	return {
		"menu": main_menu,
		"server": server,
		"client": client,
		"menu_control": menu_control,
		"settings_window": settings_window,
		"join_friends_container": join_friends_container,
		"friends_scroll": friends_scroll
	}


func test_style_button_hover_applies_shared_hover_and_focus_styles() -> void:
	var main_menu: MainMenu = auto_free(MainMenu.new())
	main_menu.button_hover_style = StyleBoxFlat.new()
	var button: Button = auto_free(Button.new())

	main_menu._style_button_hover(button)

	assert_object(button.get_theme_stylebox("hover")).is_same(main_menu.button_hover_style)
	assert_object(button.get_theme_stylebox("focus")).is_same(main_menu.button_hover_style)
	assert_that(button.get_theme_color("font_hover_color")).is_equal(Color(0.82, 1.0, 0.96))


func test_debug_forwards_arguments_to_debug_signal() -> void:
	var main_menu: MainMenu = auto_free(MainMenu.new())
	var received: Array[Array] = []
	Debug.debug.connect(func(args: Array) -> void: received.append(args), CONNECT_ONE_SHOT)

	main_menu.debug("main menu", 3)

	assert_that(received).is_equal([["main menu", 3]])


func test_new_game_starts_server_and_switches_to_client() -> void:
	var context: Dictionary = _create_menu()
	var main_menu: MainMenuWithFriends = context.menu
	var menu_control: Control = context.menu_control
	var client: Client = context.client

	main_menu._on_new_game_button_pressed()

	verify(context.server).start()
	assert_bool(menu_control.visible).is_false()
	assert_bool(client.visible).is_true()


func test_settings_button_opens_and_close_button_hides_settings_window() -> void:
	var context: Dictionary = _create_menu()
	var main_menu: MainMenuWithFriends = context.menu
	var settings_window: MarbleWindow = context.settings_window
	settings_window.visible = false

	main_menu._on_settings_button_pressed()
	assert_bool(settings_window.visible).is_true()

	main_menu._on_close_settings_button_pressed()
	assert_bool(settings_window.visible).is_false()


func test_show_friends_displays_joinable_and_non_joinable_sessions() -> void:
	var context: Dictionary = _create_menu()
	var main_menu: MainMenuWithFriends = context.menu
	var friends_container: VBoxContainer = context.join_friends_container
	var friends_scroll: ScrollContainer = context.friends_scroll
	main_menu.friends = [
		{"name": "Alice", "id": 42, "lobby_id": 1234},
		{"name": "Bob", "lobby_id": 0}
	]

	main_menu._on_show_friends_button_pressed()

	assert_bool(friends_scroll.visible).is_true()
	assert_int(friends_container.get_child_count()).is_equal(2)
	var join_button: Button = friends_container.get_child(0)
	assert_str(join_button.text).is_equal("Join Alice")
	assert_bool(join_button.disabled).is_false()
	assert_that(join_button.custom_minimum_size).is_equal(Vector2(280, 40))
	var unavailable_button: Button = friends_container.get_child(1)
	assert_str(unavailable_button.text).is_equal("Bob — Not joinable")
	assert_bool(unavailable_button.disabled).is_true()

	join_button.pressed.emit()
	verify(context.client).join_lobby(1234, "Alice")


func test_show_friends_displays_empty_state_when_no_friends_are_playing() -> void:
	var context: Dictionary = _create_menu()
	var main_menu: MainMenuWithFriends = context.menu
	var friends_container: VBoxContainer = context.join_friends_container
	var friends_scroll: ScrollContainer = context.friends_scroll
	var old_button: Button = Button.new()
	friends_container.add_child(old_button)
	main_menu.friends = []

	main_menu._on_show_friends_button_pressed()

	assert_bool(friends_scroll.visible).is_true()
	assert_bool(old_button.is_queued_for_deletion()).is_true()
	assert_int(friends_container.get_child_count()).is_equal(1)
	assert_bool(friends_container.get_child(0) is Label).is_true()
	assert_str((friends_container.get_child(0) as Label).text).is_equal(
		"Steam reports no friends currently playing this game. Friends must be online and have game details visible."
	)


func test_show_friends_reports_steam_query_error_instead_of_empty_state() -> void:
	var context: Dictionary = _create_menu()
	var main_menu: MainMenuWithFriends = context.menu
	var friends_container: VBoxContainer = context.join_friends_container
	main_menu.query_error = "Steam API failed to initialize: Steam client not connected."

	main_menu._on_show_friends_button_pressed()

	assert_int(friends_container.get_child_count()).is_equal(1)
	assert_str((friends_container.get_child(0) as Label).text).is_equal(main_menu.query_error)


func test_friend_with_connect_rich_presence_is_listed_when_game_info_is_missing() -> void:
	var main_menu: MainMenu = auto_free(MainMenu.new())
	var friend: Dictionary = main_menu._friend_entry_from_game_data(
		42, "Alice", {}, "+connect_lobby 1234", 4041750
	)

	assert_that(friend).is_equal(
		{"name": "Alice", "id": 42, "lobby_id": 1234, "joinable": true}
	)


func test_friend_lobby_uses_game_info_before_rich_presence_fallback() -> void:
	var main_menu: MainMenu = auto_free(MainMenu.new())
	var friend: Dictionary = main_menu._friend_entry_from_game_data(
		42, "Alice", {"id": 4041750, "lobby": 1234}, "+connect_lobby 5678", 4041750
	)

	assert_int(friend.lobby_id).is_equal(1234)


func test_friend_from_different_app_is_not_listed_even_with_connect_presence() -> void:
	var main_menu: MainMenu = auto_free(MainMenu.new())
	var friend: Dictionary = main_menu._friend_entry_from_game_data(
		42, "Alice", {"id": 4041660, "lobby": 1234}, "+connect_lobby 5678", 4041750
	)

	assert_that(friend).is_empty()


func test_invalid_connect_presence_does_not_produce_a_joinable_lobby() -> void:
	var main_menu: MainMenu = auto_free(MainMenu.new())

	assert_int(main_menu._lobby_id_from_connect_string("+connect_lobby unknown")).is_equal(0)
	assert_int(main_menu._lobby_id_from_connect_string("+join_lobby 1234")).is_equal(0)


func test_show_friends_displays_empty_state_when_friend_has_no_visible_lobby() -> void:
	var context: Dictionary = _create_menu()
	var main_menu: MainMenuWithFriends = context.menu
	var friends_container: VBoxContainer = context.join_friends_container
	var friends_scroll: ScrollContainer = context.friends_scroll
	main_menu.friends = [{"name": "Alice", "lobby_id": "No valid lobby"}]

	main_menu._on_show_friends_button_pressed()

	assert_bool(friends_scroll.visible).is_true()
	assert_int(friends_container.get_child_count()).is_equal(1)
	assert_bool(friends_container.get_child(0) is Button).is_true()
	assert_bool((friends_container.get_child(0) as Button).disabled).is_true()
	assert_str((friends_container.get_child(0) as Button).text).is_equal("Alice — Not joinable")


func test_friend_who_left_session_gets_feedback_without_joining() -> void:
	var context: Dictionary = _create_menu()
	var main_menu: MainMenuWithFriends = context.menu
	var friends_container: VBoxContainer = context.join_friends_container
	main_menu.friend_lobby_is_current = false
	main_menu.friends = [{"name": "Alice", "id": 42, "lobby_id": 1234}]

	main_menu._on_show_friends_button_pressed()
	(friends_container.get_child(0) as Button).pressed.emit()

	verify_no_interactions(context.client)
	assert_int(friends_container.get_child_count()).is_equal(2)
	assert_str((friends_container.get_child(1) as Label).text).contains("no longer")


func test_load_game_button_forwards_debug_message() -> void:
	var main_menu: MainMenu = auto_free(MainMenu.new())
	var received: Array[Array] = []
	Debug.debug.connect(func(args: Array) -> void: received.append(args), CONNECT_ONE_SHOT)

	main_menu._on_load_game_button_pressed()

	assert_that(received).is_equal([["_on_load_game_button_pressed"]])