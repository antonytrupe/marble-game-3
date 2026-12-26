class_name Client
extends Control

signal current_character_updated(character: MarbleCharacter)

const CLIENT_SETTINGS_PATH: String = "user://client_settings.cfg"
const CAMERA_SETTINGS_SECTION_PREFIX: String = "camera."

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

var lobby_id: int

func debug(...args: Array) -> void:
	Debug.debug.emit(args)


func _steam_signals() -> void:
	Steam.lobby_joined.connect(_on_lobby_joined)


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.server_disconnected.connect(_server_disconnected)
	_steam_signals()
	_client_settings.load(CLIENT_SETTINGS_PATH)
	_settings_save_timer = Timer.new()
	_settings_save_timer.one_shot = true
	_settings_save_timer.wait_time = 0.5
	_settings_save_timer.timeout.connect(_save_client_settings)
	add_child(_settings_save_timer)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		_save_client_settings()


@warning_ignore("shadowed_variable")
func join_lobby(lobby_id: int) -> void:
	#debug("Attempting to join lobby %s" % lobby_id)
	# Make the lobby join request to Steam
	Steam.joinLobby(lobby_id)
#ui.visible=true


@warning_ignore("shadowed_variable")
func _on_lobby_joined(lobby_id: int, _permissions: int, _locked: bool, _response: int) -> void:
	#debug("_on_lobby_joined")
	if Steam.getLobbyOwner(lobby_id) == Steam.getSteamID():
		# We're probably hosting so we can ignore this
		#debug('this is us')
		return

	# But if we're joining
	var peer: SteamMultiplayerPeer = SteamMultiplayerPeer.new()
	peer.debug_level = SteamMultiplayerPeer.DEBUG_LEVEL_PEER  # <- optional, adds info to log
	peer.connect_to_lobby(lobby_id)
	multiplayer.multiplayer_peer = peer
	self.lobby_id = lobby_id


func is_server() -> bool:
	return multiplayer.is_server()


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
	current_character_updated.emit(current_character)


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
	visible = true
	world.visible = true
	server.request_current_character.rpc_id(1)

#debug("_on_connected_to_server")
# var steam_id = Steam.getSteamID()
#return "steam:"+str(steam_id)
#server.set_client_player_id.rpc_id(1,"steam:"+str(steam_id))


func _server_disconnected() -> void:
	#debug("_server_disconnected")
	Steam.leaveLobby(lobby_id)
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
