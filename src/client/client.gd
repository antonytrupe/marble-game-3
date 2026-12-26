class_name Client
extends Control

signal current_character_updated(character: MarbleCharacter)
signal lobby_join_status_changed(message: String, is_error: bool)

const CLIENT_SETTINGS_PATH: String = "user://client_settings.cfg"
const CAMERA_SETTINGS_SECTION_PREFIX: String = "camera."
const HEALTH_SETTINGS_SECTION: String = "general"
const SHOW_ALL_HEALTH_KEY: String = "show_all_health_indicators"
const LOBBY_JOIN_TIMEOUT: float = 15.0

@onready var server: Server = $/root/Game/Server
@onready var world: World = $/root/Game/World
@onready var main_menu: MarbleWindow = $/root/Game/MainMenu
@onready var chat_text_edit: TextEdit = %ChatInput
@onready var chat_window: MarbleWindow = %ChatWindow
@onready var actions: ActionsWindow = %MarbleActionsWindow
@onready var crosshairs: ColorRect = %CrossHairs

var current_character: MarbleCharacter
var last_chat_message: String = ""
var _client_settings: ConfigFile = ConfigFile.new()
var _settings_dirty: bool = false
var _settings_save_timer: Timer
var _health_feedback_timer: Timer
var show_all_health_indicators: bool = false

var lobby_id: int
var _pending_lobby_id: int = 0
var _pending_lobby_name: String = ""
var _lobby_join_timeout: Timer

func debug(...args: Array) -> void:
	Debug.debug.emit(args)


func _steam_signals() -> void:
	if not Steam.lobby_joined.is_connected(_on_lobby_joined):
		Steam.lobby_joined.connect(_on_lobby_joined)


func _ready() -> void:
	if not multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.connect(_on_connected_to_server)
	if not multiplayer.server_disconnected.is_connected(_server_disconnected):
		multiplayer.server_disconnected.connect(_server_disconnected)
	_steam_signals()
	_client_settings.load(CLIENT_SETTINGS_PATH)
	_settings_save_timer = Timer.new()
	_settings_save_timer.one_shot = true
	_settings_save_timer.wait_time = 0.5
	_settings_save_timer.timeout.connect(_save_client_settings)
	add_child(_settings_save_timer)
	_health_feedback_timer = Timer.new()
	_health_feedback_timer.one_shot = true
	_health_feedback_timer.wait_time = 3.0
	_health_feedback_timer.timeout.connect(_clear_health_feedback)
	add_child(_health_feedback_timer)
	show_all_health_indicators = bool(get_client_setting(
		HEALTH_SETTINGS_SECTION, SHOW_ALL_HEALTH_KEY, false
	))
	for health_visibility_toggle: CheckButton in _health_visibility_toggles():
		health_visibility_toggle.set_pressed_no_signal(show_all_health_indicators)
		health_visibility_toggle.toggled.connect(_on_health_visibility_toggled)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		_save_client_settings()


@warning_ignore("shadowed_variable")
func join_lobby(target_lobby_id: int, friend_name: String = "friend") -> bool:
	if target_lobby_id <= 0:
		_emit_lobby_join_status("This friend's lobby is not available to join.", true)
		return false
	if _pending_lobby_id > 0:
		_emit_lobby_join_status("A lobby join is already in progress. Please wait.", true)
		return false
	if not _is_steam_running():
		_emit_lobby_join_status("Steam is not available. Please start Steam and try again.", true)
		return false
	if target_lobby_id == lobby_id and multiplayer.has_multiplayer_peer():
		_emit_lobby_join_status("You are already connected to this lobby.", false)
		return false

	_pending_lobby_id = target_lobby_id
	_pending_lobby_name = friend_name
	_leave_current_lobby_for_transition()
	_start_lobby_join_timeout()
	current_character = null
	world.visible = false
	main_menu.visible = true
	_emit_lobby_join_status("Joining %s's Steam lobby..." % friend_name, false)
	_request_steam_lobby_join(target_lobby_id)
	return true


func _is_steam_running() -> bool:
	return Steam.isSteamRunning()


func _request_steam_lobby_join(target_lobby_id: int) -> void:
	Steam.joinLobby(target_lobby_id)


func _leave_steam_lobby(target_lobby_id: int) -> void:
	Steam.leaveLobby(target_lobby_id)


func _get_steam_lobby_owner(target_lobby_id: int) -> int:
	return Steam.getLobbyOwner(target_lobby_id)


func _disconnect_multiplayer_peer() -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	var old_peer: MultiplayerPeer = multiplayer.multiplayer_peer
	multiplayer.multiplayer_peer = null
	old_peer.close()


func _leave_current_lobby_for_transition() -> void:
	var previous_lobby_id: int = lobby_id
	var server_lobby_id: int = server.lobby_id
	if server_lobby_id > 0:
		server.leave_lobby_for_transition()
	else:
		_disconnect_multiplayer_peer()
		if previous_lobby_id > 0:
			_leave_steam_lobby(previous_lobby_id)
	if previous_lobby_id > 0 and previous_lobby_id != server_lobby_id:
		if server_lobby_id > 0:
			_leave_steam_lobby(previous_lobby_id)
	lobby_id = 0


func _emit_lobby_join_status(message: String, is_error: bool) -> void:
	lobby_join_status_changed.emit(message, is_error)


func _start_lobby_join_timeout() -> void:
	if not _lobby_join_timeout:
		_lobby_join_timeout = Timer.new()
		_lobby_join_timeout.one_shot = true
		_lobby_join_timeout.wait_time = LOBBY_JOIN_TIMEOUT
		_lobby_join_timeout.timeout.connect(_on_lobby_join_timeout)
		add_child(_lobby_join_timeout)
	_lobby_join_timeout.start()


func _stop_lobby_join_timeout() -> void:
	if _lobby_join_timeout:
		_lobby_join_timeout.stop()


func _on_lobby_join_timeout() -> void:
	if _pending_lobby_id > 0:
		_fail_lobby_join("Steam did not respond to the lobby join request. Please refresh the friends list and try again.")


@warning_ignore("shadowed_variable")
func _on_lobby_joined(joined_lobby_id: int, _permissions: int, _locked: bool, response: int) -> void:
	if _pending_lobby_id <= 0 or joined_lobby_id != _pending_lobby_id:
		if response == Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS and joined_lobby_id != lobby_id:
			if _get_steam_lobby_owner(joined_lobby_id) != Steam.getSteamID():
				_leave_steam_lobby(joined_lobby_id)
		return
	_stop_lobby_join_timeout()
	if response != Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
		_fail_lobby_join(_lobby_join_failure_message(response))
		return

	var owner_id: int = _get_steam_lobby_owner(joined_lobby_id)
	if owner_id <= 0:
		_leave_steam_lobby(joined_lobby_id)
		_fail_lobby_join("Your friend's lobby is no longer available.")
		return
	if owner_id == Steam.getSteamID():
		_leave_steam_lobby(joined_lobby_id)
		_fail_lobby_join("This lobby is owned by your account and cannot be joined as a friend session.")
		return

	var connection_error: Error = _connect_peer_to_lobby(joined_lobby_id)
	if connection_error != OK:
		_leave_steam_lobby(joined_lobby_id)
		_fail_lobby_join("Could not connect to your friend's lobby (network error %d)." % connection_error)
		return

	var joined_friend_name: String = _pending_lobby_name
	lobby_id = joined_lobby_id
	_pending_lobby_id = 0
	_pending_lobby_name = ""
	_emit_lobby_join_status("Joined %s's lobby. Connecting to the game..." % joined_friend_name, false)


func _connect_peer_to_lobby(target_lobby_id: int) -> Error:
	var peer: SteamMultiplayerPeer = SteamMultiplayerPeer.new()
	peer.debug_level = SteamMultiplayerPeer.DEBUG_LEVEL_PEER
	var connection_error: Error = peer.connect_to_lobby(target_lobby_id)
	if connection_error != OK:
		peer.close()
		return connection_error
	multiplayer.multiplayer_peer = peer
	return OK


func _lobby_join_failure_message(response: int) -> String:
	match response:
		2:
			return "Your friend's lobby is no longer available."
		3:
			return "Steam did not allow you to join your friend's lobby."
		4:
			return "Your friend's lobby is full."
		6:
			return "You are not allowed to join your friend's lobby."
		_:
			return "Could not join your friend's lobby (Steam error %d)." % response


func _fail_lobby_join(message: String) -> void:
	_stop_lobby_join_timeout()
	_pending_lobby_id = 0
	_pending_lobby_name = ""
	lobby_id = 0
	current_character = null
	main_menu.visible = true
	visible = false
	world.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_emit_lobby_join_status(message, true)


func is_server() -> bool:
	return multiplayer.is_server()


func show_game_ui() -> void:
	visible = true
	crosshairs.visible = true


func _input(event: InputEvent) -> void:
	if current_character:
		if event is InputEventMouseMotion:
			if (
					Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
					or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)
			):
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				if is_server():
					current_character.server_turn(event.relative)
				else:
					current_character.server_turn.rpc_id(1, event.relative)
				current_character._rotate_camera(event.relative)
				_queue_settings_save()
			#current_character.server_turn(event.relative)
			else:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if current_character:
		#only if we're not typing
		if ! chat_window.visible:
			#interact
			if Input.is_action_just_pressed("interact_right"):
				if is_server():
					current_character.interact(MarbleCharacter.INTERACT.RIGHT)
				else:
					current_character.interact.rpc_id(1, MarbleCharacter.INTERACT.RIGHT)
			if Input.is_action_just_pressed("interact_left"):
				if is_server():
					current_character.interact(MarbleCharacter.INTERACT.LEFT)
				else:
					current_character.interact.rpc_id(1, MarbleCharacter.INTERACT.LEFT)

			# Jump
			if Input.is_action_just_pressed("jump") or \
					current_character.flying and Input.is_action_pressed("jump"):
				if is_server():
					current_character.server_jump()
				else:
					current_character.server_jump.rpc_id(1)
			#current_character.server_jump()

			#fly
			if Input.is_action_pressed("fly"):
				if is_server():
					current_character.server_fly()
				else:
					current_character.server_fly.rpc_id(1)
			#current_character.server_fly()

			#moving
			var input_dir: Vector2 = Input.get_vector("left", "right", "forward", "backward")
			if input_dir != Vector2.ZERO:
				var desired_mode: int = MarbleCharacter.MODE.HUSTLE if Input.is_action_pressed(
						"sprint") else MarbleCharacter.MODE.WALK
				if is_server():
					current_character.server_set_mode(desired_mode)
				else:
					current_character.server_set_mode.rpc_id(1, desired_mode)

			if is_server():
				current_character.server_move(input_dir)
			else:
				current_character.server_move.rpc_id(1, input_dir)
			#current_character.server_move(input_dir)

			#rotate right hand inventory
			if Input.is_key_pressed(KEY_ALT) and current_character.right_inventory:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				if event is InputEventMouseButton:
					var scroll_amount: float = 0
					if (Input.is_mouse_button_pressed(MOUSE_BUTTON_WHEEL_UP)):
						scroll_amount = - event.factor if event.factor else -1.0
					elif (Input.is_mouse_button_pressed(MOUSE_BUTTON_WHEEL_DOWN)):
						scroll_amount = event.factor if event.factor else 1.0
					# SPIN: Update the Y equilibrium point
					var current_y: float = current_character.inventory_right_marker.get_param_y(
							Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT)
					current_character.inventory_right_marker.set_param_y(
							Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT,
							current_y + (scroll_amount * 0.3))

				if event is InputEventMouseMotion:
					# SIDE-TO-SIDE: Update the Z equilibrium point (Forward axis)
					var current_z: float = current_character.inventory_right_marker.get_param_z(
							Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT)
					current_character.inventory_right_marker.set_param_z(
							Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT,
							current_z + (event.relative.x * 0.005))

					# FRONT-TO-BACK: Update the X equilibrium point (Right axis)
					var current_x: float = current_character.inventory_right_marker.get_param_x(
							Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT)
					current_character.inventory_right_marker.set_param_x(
							Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT,
							current_x + (-event.relative.y * 0.005))

			#rotate left hand inventory
			elif Input.is_key_pressed(KEY_CTRL) and current_character.left_inventory:
				if event is InputEventMouseButton:
					var scroll_amount: float = 0
					if (Input.is_mouse_button_pressed(MOUSE_BUTTON_WHEEL_UP)):
						scroll_amount = - event.factor if event.factor else -1.0
					elif (Input.is_mouse_button_pressed(MOUSE_BUTTON_WHEEL_DOWN)):
						scroll_amount = event.factor if event.factor else 1.0
					# SPIN: Update the Y equilibrium point
					var current_y: float = current_character.inventory_left_marker.get_param_y(
							Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT)
					current_character.inventory_left_marker.set_param_y(
							Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT,
							current_y + (scroll_amount * 0.1))

				if event is InputEventMouseMotion:
					# SIDE-TO-SIDE: Update the Z equilibrium point (Forward axis)
					var current_z: float = current_character.inventory_left_marker.get_param_z(
							Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT)
					current_character.inventory_left_marker.set_param_z(
							Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT,
							current_z + (event.relative.x * 0.005))

					# FRONT-TO-BACK: Update the X equilibrium point (Right axis)
					var current_x: float = current_character.inventory_left_marker.get_param_x(
							Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT)
					current_character.inventory_left_marker.set_param_x(
							Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT,
							current_x + (event.relative.y * 0.005))

			else:
				#handle moving the camera forward
				if (Input.is_mouse_button_pressed(MOUSE_BUTTON_WHEEL_UP)):
					var scroll_amount: float = - event.factor if event.factor else -1.0
					current_character.camera_zoom(scroll_amount)
					_queue_settings_save()
				#current_character.server_camera_zoom(scroll_amount)

				#handle moving the camera backwards
				if (Input.is_mouse_button_pressed(MOUSE_BUTTON_WHEEL_DOWN)):
					var scroll_amount: float = event.factor if event.factor else 1.0
					current_character.camera_zoom(scroll_amount)
					_queue_settings_save()
	#current_character.server_camera_zoom(scroll_amount)

	if Input.is_action_just_pressed("escape"):
		#show the menu
		main_menu.visible = ! main_menu.visible
		crosshairs.visible = ! crosshairs.visible

	if Input.is_action_just_pressed("command"):
		chat_window.visible = ! chat_window.visible
		#chat_mode = !chat_mode

		if chat_window.visible:
			chat_text_edit.grab_focus()
			chat_text_edit.text = "/"
			chat_text_edit.set_caret_column(1)
		else:
			chat_text_edit.release_focus()

	if Input.is_action_just_pressed("chat"):
		chat_window.visible = ! chat_window.visible
		#chat_mode = !chat_mode
		if chat_window.visible:
			chat_text_edit.grab_focus()
		else:
			chat_text_edit.release_focus()
			if chat_text_edit.text != "":
				last_chat_message = chat_text_edit.text
			server.chat.rpc_id(1, chat_text_edit.text)
			chat_text_edit.text = ""

	if Input.is_action_just_pressed("chat_last"):
		if ! chat_window.visible:
			chat_window.visible = true
			chat_text_edit.text = last_chat_message
			chat_text_edit.grab_focus()
			chat_text_edit.set_caret_column(last_chat_message.length())


#this is for the server to tell this client who it's character is
@rpc()
func set_current_character(character_id: String) -> void:
	#debug('set_current_character:', character_id)
	show_game_ui()
	_save_client_settings()
	current_character = world.characters.get_node_or_null(character_id) as MarbleCharacter
	while not current_character:
		await world.characters.child_entered_tree
		current_character = world.characters.get_node_or_null(character_id) as MarbleCharacter
	if not current_character.is_node_ready():
		await current_character.ready
	current_character.camera.make_current()
	Debug.info.emit(["Active camera set for current character: %s" % current_character.name])
	_restore_camera_state(_client_settings, current_character)
	_update_current_health_display()
	_refresh_health_indicators()
	current_character_updated.emit(current_character)


func _on_character_health_changed(
		character: MarbleCharacter,
		previous_health: float,
		current_health: float
) -> void:
	if character == current_character:
		_update_current_health_display()
	if character != current_character and not _is_character_targeted(character):
		return

	var health_change: float = current_health - previous_health
	if is_zero_approx(health_change):
		return
	var amount: String = _format_health_value(absf(health_change))
	var current: String = _format_health_value(current_health)
	var maximum: String = _format_health_value(character.max_health)
	var feedback: Label = _health_feedback_label()
	if not feedback:
		return

	var target_feedback: bool = character != current_character
	if is_zero_approx(current_health):
		feedback.text = "DEFEATED! %s damage | HP %s / %s" % [amount, current, maximum]
		feedback.add_theme_color_override("font_color", Color(1.0, 0.65, 0.2))
	elif health_change < 0.0:
		feedback.text = "%s: %s damage | HP %s / %s" % [
			"Damage dealt" if target_feedback else "Damage received", amount, current, maximum
		]
		feedback.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
	else:
		feedback.text = "%s: +%s HP | HP %s / %s" % [
			"Healing dealt" if target_feedback else "Healing received", amount, current, maximum
		]
		feedback.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65))
	feedback.visible = true
	if _health_feedback_timer:
		_health_feedback_timer.start()


func _on_character_max_health_changed(character: MarbleCharacter) -> void:
	if character == current_character:
		_update_current_health_display()


func should_show_health_indicator(character: MarbleCharacter) -> bool:
	return not character.is_alive() or show_all_health_indicators or _is_character_targeted(character)


func _is_character_targeted(character: MarbleCharacter) -> bool:
	if not current_character or not is_instance_valid(current_character.raycast):
		return false
	return current_character.raycast.get_target() == character


func _on_health_visibility_toggled(enabled: bool) -> void:
	show_all_health_indicators = enabled
	set_client_setting(HEALTH_SETTINGS_SECTION, SHOW_ALL_HEALTH_KEY, enabled)
	for health_visibility_toggle: CheckButton in _health_visibility_toggles():
		health_visibility_toggle.set_pressed_no_signal(enabled)
	_refresh_health_indicators()


func _refresh_health_indicators() -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.characters):
		return
	for child: Node in world.characters.get_children():
		if child is MarbleCharacter:
			(child as MarbleCharacter)._update_health_indicator_visibility()


func _update_current_health_display() -> void:
	var health_label: Label = get_node_or_null("HealthPanel/HealthLayout/HealthLabel") as Label
	if not health_label or not current_character:
		return
	var defeated_status: String = "DEFEATED | " if not current_character.is_alive() else ""
	health_label.text = "%sHP: %s / %s" % [
		defeated_status,
		_format_health_value(current_character.health),
		_format_health_value(current_character.max_health),
	]


func _health_feedback_label() -> Label:
	return get_node_or_null("HealthPanel/HealthLayout/HealthFeedback") as Label


func _health_visibility_toggle() -> CheckButton:
	if not is_instance_valid(main_menu):
		return null
	return main_menu.get_node_or_null(
		"../SettingsWindow/SettingsContent/ShowAllHealthIndicators"
	) as CheckButton


func _hud_health_visibility_toggle() -> CheckButton:
	return get_node_or_null("HealthPanel/HealthLayout/HealthVisibilityToggle") as CheckButton


func _health_visibility_toggles() -> Array[CheckButton]:
	var toggles: Array[CheckButton] = []
	var settings_toggle: CheckButton = _health_visibility_toggle()
	if settings_toggle:
		toggles.append(settings_toggle)
	var hud_toggle: CheckButton = _hud_health_visibility_toggle()
	if hud_toggle:
		toggles.append(hud_toggle)
	return toggles


func _clear_health_feedback() -> void:
	var feedback: Label = _health_feedback_label()
	if feedback:
		feedback.visible = false


func _format_health_value(value: float) -> String:
	var rounded_value: float = roundf(value)
	return str(int(rounded_value)) if is_equal_approx(value, rounded_value) else "%.1f" % value


func _camera_settings_section(character: MarbleCharacter) -> String:
	return CAMERA_SETTINGS_SECTION_PREFIX + str(character.name)


func set_client_setting(section: String, key: String, value: Variant) -> void:
	_client_settings.set_value(section, key, value)
	_mark_client_settings_dirty()


func get_client_setting(section: String, key: String, default_value: Variant = null) -> Variant:
	return _client_settings.get_value(section, key, default_value)


func _store_camera_state(settings: ConfigFile, character: MarbleCharacter) -> void:
	var section: String = _camera_settings_section(character)
	settings.set_value(section, "camera_pivot_transform", character.camera_pivot.transform)
	settings.set_value(section, "camera_transform", character.camera.transform)


func _restore_camera_state(settings: ConfigFile, character: MarbleCharacter) -> void:
	var section: String = _camera_settings_section(character)
	if settings.has_section_key(section, "camera_pivot_transform"):
		var pivot_transform: Variant = settings.get_value(section, "camera_pivot_transform")
		if pivot_transform is Transform3D:
			character.camera_pivot.transform = pivot_transform
	if settings.has_section_key(section, "camera_transform"):
		var camera_transform: Variant = settings.get_value(section, "camera_transform")
		if camera_transform is Transform3D:
			character.camera.transform = camera_transform


func _queue_settings_save() -> void:
	if not current_character:
		return
	_store_camera_state(_client_settings, current_character)
	_mark_client_settings_dirty()


func _mark_client_settings_dirty() -> void:
	_settings_dirty = true
	if _settings_save_timer:
		_settings_save_timer.start()


func _save_client_settings() -> void:
	if not _settings_dirty:
		return
	var error: Error = _client_settings.save(CLIENT_SETTINGS_PATH)
	if error != OK:
		debug("Failed to save client settings: ", error)
	else:
		_settings_dirty = false


func _on_connected_to_server() -> void:
	main_menu.visible = false
	show_game_ui()
	world.visible = true
	server.request_current_character.rpc_id(1)

#debug("_on_connected_to_server")
# var steam_id = Steam.getSteamID()
#return "steam:"+str(steam_id)
#server.set_client_player_id.rpc_id(1,"steam:"+str(steam_id))


func _server_disconnected() -> void:
	if _pending_lobby_id > 0:
		return
	if lobby_id > 0:
		_leave_steam_lobby(lobby_id)
	lobby_id = 0
	current_character = null
	main_menu.visible = true
	visible = false
	world.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


@rpc("authority", "call_local", "reliable")
func update_action_feedback(
		action_id: String,
		action_index: int,
		failure_state: Dictionary
) -> void:
	if not current_character or action_id.is_empty():
		return
	var action: Action
	for queued_action: Action in current_character.actions:
		if queued_action.failure_queue_id == action_id:
			action = queued_action
			break
	if not action and action_index >= 0 and action_index < current_character.actions.size():
		var indexed_action: Action = current_character.actions[action_index]
		if not indexed_action.failure_placeholder:
			action = indexed_action
			action.failure_queue_id = action_id
	if failure_state.is_empty():
		if action and action.failure_placeholder:
			current_character.actions.erase(action)
			actions.update_actions()
		elif action:
			action.set_failure_state({})
			actions.update_actions()
		return

	if not action:
		if action_index < 0:
			actions.blink_failure()
			return
		action = Action.new(
			MarbleCharacter.INTERACT.RIGHT, null, Callable(), null, Callable(), null, Callable()
		)
		action.failure_queue_id = action_id
		action.failure_placeholder = true
		current_character.actions.insert(mini(action_index, current_character.actions.size()), action)
	action.set_failure_state(failure_state)
	actions.blink_failure()
	actions.update_actions()
