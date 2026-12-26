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

func _ready() -> void:
	button_hover_style = StyleBoxFlat.new()
	button_hover_style.bg_color = Color(0.16, 0.24, 0.25)
	button_hover_style.border_color = Color(0.35, 0.85, 0.78)
	button_hover_style.set_border_width_all(2)
	button_hover_style.set_corner_radius_all(4)

	for button: Button in main_menu.find_children("*", "Button", true, false):
		_style_button_hover(button)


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


func get_friends_in_game() -> Array:
	var friends_playing_this_game: Array = []
	var friend_count: int = Steam.getFriendCount(Steam.FRIEND_FLAG_IMMEDIATE)
	var app_id: int = Steam.getAppID()
	#debug("app_id:",app_id)
	for i: int in range(0, friend_count):
		var steam_id: int = Steam.getFriendByIndex(i, Steam.FRIEND_FLAG_IMMEDIATE)
		#debug("steam_id:",steam_id)
		var game_info: Dictionary = Steam.getFriendGamePlayed(steam_id)
		# Check if they are playing a game
		if game_info.has("id"):
			#debug("game_info[id]:",game_info["id"])
			#var app_id = game_info["id"]
			# Optional: Check if they are playing YOUR specific game
			if game_info["id"] == app_id:
				var friend_name: String = Steam.getFriendPersonaName(steam_id)
				friends_playing_this_game.append(
						{"name": friend_name,
							"id": steam_id,
							"lobby_id": game_info.get("lobby", 0)  # Get lobby ID if available
						})

	#debug(friends_playing_this_game)
	return friends_playing_this_game


func _on_show_friends_button_pressed() -> void:
	var friends: Array = get_friends_in_game()
	# clear the join buttons
	for child: Node in join_friends_container.get_children():
		join_friends_container.remove_child(child)
		child.queue_free()

	var has_joinable_friends := false

	for friend: Dictionary in friends:
		var lobby_id: Variant = friend.get("lobby_id", 0)
		if typeof(lobby_id) != TYPE_INT or lobby_id <= 0:
			continue
		# 1. Create the button instance
		var my_button: Button = Button.new()

		# 2. Set properties (Text, Size, Position)
		my_button.text = "Join %s" % friend.name
		my_button.custom_minimum_size = Vector2(280, 40)
		my_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_button_hover(my_button)
		#my_button.position = Vector2(100, 100)
		#my_button.custom_minimum_size = Vector2(200, 50)

		# 3. Connect the "pressed" signal to a function
		my_button.pressed.connect(_on_join_friend_button_pressed.bind(friend))

		# 4. Add it to the current node
		join_friends_container.add_child(my_button)
		has_joinable_friends = true

	if not has_joinable_friends:
		var empty_label: Label = Label.new()
		empty_label.text = "No friends are currently joinable."
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		join_friends_container.add_child(empty_label)

	friends_scroll.visible = true


func _on_join_friend_button_pressed(friend: Dictionary) -> void:
	#debug(friend)
	var lobby_id: int = int(friend.lobby_id)
	client.join_lobby(lobby_id)


func _on_load_game_button_pressed() -> void:
	debug("_on_load_game_button_pressed")
	#TODO


func _on_quit_button_pressed() -> void:
	#client.quit()
	server.quit()
	get_tree().quit(0)


func _on_delete_data_button_pressed() -> void:
	Persistance.new_game.emit()
