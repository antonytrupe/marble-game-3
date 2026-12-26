class_name MainMenu
extends Node

#const PORT = 9999
@onready var server: Server = %Server
@onready var client: Client = %Client
@onready var main_menu: Control = %MainMenu
@onready var join_friends_container: Container = %JoinFriendsContainer
@onready var friends_scroll: ScrollContainer = %FriendsScroll
@onready var settings_window: MarbleWindow = %SettingsWindow
var button_hover_style: StyleBoxFlat
var friend_status_label: Label
var _friend_query_error: String = ""

func _ready() -> void:
	button_hover_style = StyleBoxFlat.new()
	button_hover_style.bg_color = Color(0.16, 0.24, 0.25)
	button_hover_style.border_color = Color(0.35, 0.85, 0.78)
	button_hover_style.set_border_width_all(2)
	button_hover_style.set_corner_radius_all(4)

	for button: Button in main_menu.find_children("*", "Button", true, false):
		_style_button_hover(button)
	if client and not client.lobby_join_status_changed.is_connected(_on_lobby_join_status_changed):
		client.lobby_join_status_changed.connect(_on_lobby_join_status_changed)
	if not Steam.friend_rich_presence_update.is_connected(_on_friend_rich_presence_update):
		Steam.friend_rich_presence_update.connect(_on_friend_rich_presence_update)


func _style_button_hover(button: Button) -> void:
	button.add_theme_stylebox_override("hover", button_hover_style)
	button.add_theme_stylebox_override("focus", button_hover_style)
	button.add_theme_color_override("font_hover_color", Color(0.82, 1.0, 0.96))

func debug(...args: Array) -> void:
	Debug.debug.emit(args)


func _on_new_game_button_pressed() -> void:
	#debug('_on_new_game_button_pressed')
	server.start()
	main_menu.visible = false
	client.visible = true


func _on_settings_button_pressed() -> void:
	settings_window.visible = true


func _on_close_settings_button_pressed() -> void:
	settings_window.visible = false


func get_friends_in_game(request_rich_presence: bool=true) -> Array:
	#//76561198769281139
	#Steam.requestUserInformation(76561198769281139,true)
	#var personaName=Steam.getFriendPersonaName(76561198769281139)
	#print(personaName)
	#print("relationship: ", Steam.getFriendRelationship(76561198769281139))
	#print("game_info: ", Steam.getFriendGamePlayed(76561198769281139))

	var friends_playing_this_game: Array = []
	_friend_query_error = ""
	if not Steam.isSteamRunning():
		_friend_query_error = "Steam is not running. Start Steam and try again."
		return friends_playing_this_game
	var init_result: Dictionary = Steam.get_steam_init_result()
	if int(init_result.get("status", -1)) != Steam.STEAM_API_INIT_RESULT_OK:
		var init_error: String = str(init_result.get("verbal", "Unknown Steam initialization error"))
		_friend_query_error = "Steam API failed to initialize: %s" % init_error
		debug("Steam API initialization failed: ", init_result)
		return friends_playing_this_game
	var friend_count: int = Steam.getFriendCount(Steam.FRIEND_FLAG_ALL)
	var app_id: int = Steam.getAppID()
	debug("Steam friend count: ", friend_count)
	#debug("app_id:", app_id)
	for i: int in range(0, friend_count):
		var steam_id: int = Steam.getFriendByIndex(i, Steam.FRIEND_FLAG_ALL)
		#debug("steam_id:",steam_id)

		Steam.requestUserInformation(steam_id, true)
		var game_info: Dictionary = Steam.getFriendGamePlayed(steam_id)
		var friend_name: String = Steam.getFriendPersonaName(steam_id)
		debug("Steam friend: ", friend_name, " (", steam_id, ")")
		if request_rich_presence:
			Steam.requestFriendRichPresence(steam_id)
		var connect_presence: String = Steam.getFriendRichPresence(steam_id, "connect")
		var friend: Dictionary = _friend_entry_from_game_data(
				steam_id, friend_name, game_info, connect_presence, app_id
		)
		if not friend.is_empty():
			friends_playing_this_game.append(friend)

	#debug(friends_playing_this_game)
	return friends_playing_this_game


func _on_show_friends_button_pressed() -> void:
	_show_friends(get_friends_in_game())


func _on_friend_rich_presence_update(_steam_id: int, app_id: int) -> void:
	if int(app_id) == Steam.getAppID() and friends_scroll.visible:
		_show_friends(get_friends_in_game(false))


func _show_friends(friends: Array) -> void:
	# clear the join buttons
	for child: Node in join_friends_container.get_children():
		join_friends_container.remove_child(child)
		child.queue_free()
	friend_status_label = null

	for friend: Dictionary in friends:
		var lobby_id: Variant = friend.get("lobby_id", 0)
		var has_lobby: bool = typeof(lobby_id) == TYPE_INT and lobby_id > 0
		var joinable: bool = bool(friend.get("joinable", has_lobby)) and has_lobby
		var my_button: Button = Button.new()
		my_button.text = "Join %s" % friend.name if joinable else "%s — Not joinable" % friend.name
		my_button.disabled = not joinable
		my_button.custom_minimum_size = Vector2(280, 40)
		my_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		my_button.tooltip_text = "Joinable Steam lobby" if joinable else "This friend has no joinable Steam lobby."
		_style_button_hover(my_button)
		if joinable:
			my_button.pressed.connect(_on_join_friend_button_pressed.bind(friend))
		join_friends_container.add_child(my_button)

	if friends.is_empty():
		var empty_label: Label = Label.new()
		if _friend_query_error.is_empty():
			empty_label.text = "Steam reports no friends currently playing this game. Friends must be online and have game details visible."
		else:
			empty_label.text = _friend_query_error
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		join_friends_container.add_child(empty_label)

	friends_scroll.visible = true


func _friend_entry_from_game_data(
		steam_id: int, friend_name: String, game_info: Dictionary, connect_presence: String, app_id: int
) -> Dictionary:
	if game_info.has("id") and int(game_info.get("id", 0)) != app_id:
		return {}
	if not game_info.has("id") and connect_presence.is_empty():
		return {}

	var lobby_id: int = int(game_info.get("lobby", 0))
	if lobby_id <= 0:
		lobby_id = _lobby_id_from_connect_string(connect_presence)
	return {
		"name": friend_name,
		"id": steam_id,
		"lobby_id": lobby_id,
		"joinable": lobby_id > 0
	}


func _lobby_id_from_connect_string(connect_presence: String) -> int:
	var connect_parts: PackedStringArray = connect_presence.strip_edges().split(" ", false, 1)
	if (
			connect_parts.size() != 2
			or connect_parts[0] != "+connect_lobby"
			or not connect_parts[1].is_valid_int()
	):
		return 0
	return int(connect_parts[1])


func _on_join_friend_button_pressed(friend: Dictionary) -> void:
	var lobby_id: int = int(friend.get("lobby_id", 0))
	var friend_name: String = str(friend.get("name", "friend"))
	if lobby_id <= 0 or not bool(friend.get("joinable", true)):
		_show_friend_status("%s's session is not currently joinable." % friend_name, true)
		return
	if not _friend_lobby_is_current(friend):
		_show_friend_status(
				"%s is no longer in a joinable lobby. Refresh the friends list and try again." % friend_name, true)
		return
	client.join_lobby(lobby_id, friend_name)


func _friend_lobby_is_current(friend: Dictionary) -> bool:
	var friend_id: int = int(friend.get("id", 0))
	if friend_id <= 0:
		return true
	var game_info: Dictionary = Steam.getFriendGamePlayed(friend_id)
	var connect_presence: String = Steam.getFriendRichPresence(friend_id, "connect")
	var current_friend: Dictionary = _friend_entry_from_game_data(
			friend_id,
			str(friend.get("name", "friend")),
			game_info,
			connect_presence,
			Steam.getAppID()
	)
	return (
			not current_friend.is_empty()
			and int(current_friend.get("lobby_id", 0)) == int(friend.get("lobby_id", 0))
	)


func _on_lobby_join_status_changed(message: String, is_error: bool) -> void:
	_show_friend_status(message, is_error)


func _show_friend_status(message: String, is_error: bool) -> void:
	if not is_instance_valid(friend_status_label):
		friend_status_label = Label.new()
		friend_status_label.name = "FriendJoinStatus"
		friend_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		friend_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		join_friends_container.add_child(friend_status_label)
	friend_status_label.text = message
	friend_status_label.add_theme_color_override(
			"font_color", Color(1.0, 0.55, 0.45) if is_error else Color(0.82, 1.0, 0.96)
	)


func _on_load_game_button_pressed() -> void:
	debug("_on_load_game_button_pressed")
	#TODO


func _on_quit_button_pressed() -> void:
	#client.quit()
	server.quit()
	get_tree().quit(0)


func _on_delete_data_button_pressed() -> void:
	Persistance.new_game.emit()
