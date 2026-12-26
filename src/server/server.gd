class_name Server
extends Node

## key is unique id
## e.g. Steam:steam_id.
## Any player that has ever logged in will have an entry here
#@export var players: Dictionary = {}
## key is peer_id from @MultiplayerPeer. only currently connected players are in this dictionary
@export var connected_players: Dictionary = {}

@onready var ui: Control = %UI
@onready var world: World = $/root/Game/World
@onready var client: Client = $/root/Game/Client
@onready var players: Node = %Players

var lobby_id: int = 0
var use_steam: bool = true
var _session_player_ids: Dictionary = {}


func _steam_signals() -> void:
	if not use_steam:
		return
	if not Steam.lobby_created.is_connected(_on_lobby_created):
		Steam.lobby_created.connect(_on_lobby_created)
# just for information
#Steam.join_requested.connect(_on_lobby_join_requested)


func _multiplayer_signals() -> void:
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func _persistance_signals() -> void:
	if not Persistance.load_started.is_connected(_clear_persisted_objects):
		Persistance.load_started.connect(_clear_persisted_objects)
	if not Persistance.load_object.is_connected(_load_object):
		Persistance.load_object.connect(_load_object)
	if not Persistance.load_finished.is_connected(_load_finished):
		Persistance.load_finished.connect(_load_finished)
	if not Persistance.entity_persisted.is_connected(_on_entity_persisted):
		Persistance.entity_persisted.connect(_on_entity_persisted)


func _load_finished() -> void:
	world.underworld_raiser(world.characters.get_children())
	world.underworld_raiser(world.fauna.get_children())
	world.underworld_raiser(world.warp_monuments.get_children())
	world.visible = true


func _load_packed_scene(p_scene_file_path: String) -> PackedScene:
	return ResourceLoader.load(p_scene_file_path) as PackedScene


func _clear_persisted_objects() -> void:
	for entity: Node in get_tree().get_nodes_in_group("persist"):
		if not is_instance_valid(entity):
			continue
		var parent: Node = entity.get_parent()
		if parent:
			parent.remove_child(entity)
			entity.free()


func _load_object(object_name: String, data: Dictionary) -> void:
	var parent_path: String = str(data.get("parent", ""))
	var node_name: String = str(data.get("name", ""))
	var scene_file_path: String = str(data.get("scene_file_path", ""))
	if node_name.is_empty() or node_name != object_name or parent_path.is_empty():
		return
	if scene_file_path == "res://src/player/player.tscn" and _is_session_scoped_player_id(node_name):
		return
	var parent: Node = get_node_or_null(parent_path)
	if not parent or scene_file_path.is_empty() or not ResourceLoader.exists(scene_file_path):
		return
	var packed_scene: PackedScene = _load_packed_scene(scene_file_path)
	if not packed_scene:
		return
	var t: Node = packed_scene.instantiate()
	if not t:
		return
	t.name = node_name.validate_node_name()

	var existing: Node = parent.get_node_or_null(NodePath(str(t.name)))
	if existing:
		parent.remove_child(existing)
		existing.free()

	if t.has_signal("ready") and t.has_method("load_post_ready"):
		t.ready.connect(t.load_post_ready.bind(data), CONNECT_ONE_SHOT)

	if t.has_method("load_pre_ready"):
		t.load_pre_ready(data)
	parent.add_child(t)


func _persist() -> void:
	Persistance.snapshot()


func _is_session_scoped_player_id(player_id: String) -> bool:
	return (
		player_id.begins_with("ENet_")
		or player_id.begins_with("SteamPeer_")
		or player_id.begins_with("Session_")
	)


func _on_entity_persisted(entity_key: String, data: Dictionary) -> void:
	var scene_file_path: String = str(data.get("scene_file_path", ""))
	var message: String
	match scene_file_path:
		"res://src/player/player.tscn":
			message = "Client persisted: %s" % str(data.get("name", entity_key))
		"res://src/character/character.tscn":
			var player_id: String = str(data.get("player_id", ""))
			var player: Player = players.get_node_or_null(NodePath(player_id)) as Player
			if player_id.is_empty() or not player or player.current_character_id != str(data.get("name", "")):
				return
			var player_name: String = str(data.get("player_name", ""))
			message = "Character persisted: %s" % str(data.get("name", entity_key))
			if not player_name.is_empty():
				message += " (client: %s)" % player_name
		_:
			return

	_report_info_to_peers(message)


func _report_info_to_peers(message: String) -> void:
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_report_info.rpc(message)
	else:
		_report_info(message)


@rpc("authority", "call_local", "reliable")
func _report_info(message: String) -> void:
	Debug.info.emit([message])


func quit() -> void:
	world.visible = false
	print("server quit")
	if use_steam:
		Steam.leaveLobby(lobby_id)
	_persist()


func leave_lobby_for_transition() -> void:
	var previous_lobby_id: int = lobby_id
	_persist()
	lobby_id = 0
	if multiplayer.has_multiplayer_peer():
		var old_peer: MultiplayerPeer = multiplayer.multiplayer_peer
		multiplayer.multiplayer_peer = null
		old_peer.close()
	if use_steam and previous_lobby_id > 0:
		Steam.leaveLobby(previous_lobby_id)
	connected_players.clear()
	_session_player_ids.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit()


func hide() -> void:
	ui.visible = false


func debug(...args: Array) -> void:
	Debug.debug.emit(args)


@warning_ignore("shadowed_variable")
func _on_lobby_created(result: int, lobby_id: int) -> void:
	if result != Steam.RESULT_OK:
		self.lobby_id = 0
		debug("Failed to create Steam lobby. Result: ", result)
		return

	self.lobby_id = lobby_id
	var peer: SteamMultiplayerPeer = SteamMultiplayerPeer.new()
	peer.host_with_lobby(lobby_id)

	multiplayer.multiplayer_peer = peer
	# Set the lobby ID
	#debug("Created a lobby: %s" % lobby_id)

	# Set this lobby as joinable, just in case, though this should be done by default
	Steam.setLobbyJoinable(lobby_id, true)

	# Allow P2P connections to fallback to being relayed through Steam if needed
	var set_relay: bool = Steam.allowP2PPacketRelay(true)
	print("Allowing Steam to be relay backup: %s" % set_relay)

	Steam.setRichPresence("connect", "+connect_lobby %s" % lobby_id)

	#set up the host player
	_on_peer_connected(multiplayer.get_unique_id())


func _prepare_steam_host() -> void:
	_on_peer_connected(1)


func start() -> void:
	use_steam = Steam.isSteamRunning()
	_multiplayer_signals()
	_persistance_signals()
	_steam_signals()
	# load everything from persistance

	#world.visible = true
	Persistance.load_game.emit()

	get_viewport().get_window().title += " - " + "SERVER"

	if use_steam:
		_prepare_steam_host()
		var lobby_members_max: int = 4
		#fires _on_lobby_created
		Steam.createLobby(Steam.LobbyType.LOBBY_TYPE_PUBLIC, lobby_members_max)
	else:
		print("Starting server without Steam (using ENet)")
		var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
		peer.create_server(9999)
		multiplayer.multiplayer_peer = peer
		_on_peer_connected(multiplayer.get_unique_id())


func get_remote_sender_id()->int:
	return multiplayer.get_remote_sender_id()


@rpc("any_peer", "call_remote", "reliable")
func request_current_character() -> void:
	if not multiplayer.is_server():
		return

	var peer_id: int = get_remote_sender_id()
	var player: Player = connected_players.get(peer_id) as Player
	if not player or player.peer_id != peer_id or player.current_character_id.is_empty():
		return

	client.set_current_character.rpc_id(peer_id, player.current_character_id)


@rpc("any_peer", "call_local")
func chat(message: String) -> void:
	if not multiplayer.is_server():
		return

	var peer_id: int = get_remote_sender_id()
	if peer_id == 0:
		peer_id = multiplayer.get_unique_id()
	var player: Player = get_authenticated_player(peer_id)
	var character: MarbleCharacter = get_controlled_character(peer_id) as MarbleCharacter
	if not player or not character:
		return

	debug(message)
	if message.begins_with("/"):
		command(message, player, character)
	else:
		character.chat_bubble.rpc(message)


func command(cmd: String, player: Player, character: MarbleCharacter) -> void:
	if not multiplayer.is_server() or not player or not character:
		return
	if not peer_controls_character(player.peer_id, character):
		return
	var parts: PackedStringArray = cmd.replace("/", "").split(" ")
	if parts.is_empty():
		return
	if parts[0] in ["persist", "teleport", "tele", "spawn"] and player.peer_id != 1:
		return

	print(cmd)
	match parts[0]:
		"persist":
			_persist()
		"loc", "pos", "position", "location":
			debug("%.f %.f %.f" % [character.position.x, character.position.y, character.position.z])
			print("%.f %.f %.f" % [character.position.x, character.position.y, character.position.z])
		"s", "switch":
			var target: Object = character.get_target()
			if target is MarbleCharacter:
				_switch_character(player, target)
			else:
				print("no target")
		"teleport", "tele":
			if parts.size() >= 4:
				character.position = Vector3(float(parts[1]), float(parts[2]), float(parts[3]))
		"spawn", "/spawn":
			_spawn(character, parts)


func get_authenticated_player(peer_id: int) -> Player:
	if peer_id <= 0:
		return null
	var player: Player = connected_players.get(peer_id) as Player
	if not player or player.peer_id != peer_id:
		return null
	return player


func get_controlled_character(peer_id: int) -> Node3D:
	var player: Player = get_authenticated_player(peer_id)
	if not player or player.current_character_id.is_empty():
		return null
	var character: Node3D = world.characters.get_node_or_null(player.current_character_id) as Node3D
	if not character or character.get("player_id") != player.name:
		return null
	return character


func peer_controls_character(peer_id: int, character: Node3D) -> bool:
	return is_instance_valid(character) and get_controlled_character(peer_id) == character


func _switch_character(player: Player, target: MarbleCharacter) -> bool:
	if not is_instance_valid(target) or target.player_id != "" and target.player_id != player.name:
		return false
	if target.name == player.current_character_id:
		return false

	var previous_character: MarbleCharacter = world.characters.get_node_or_null(
			player.current_character_id) as MarbleCharacter
	if previous_character and previous_character.get_multiplayer_authority() == player.peer_id:
		previous_character.set_multiplayer_authority(1)
	target.set_multiplayer_authority(player.peer_id)
	if not player.characters.has(target.name):
		player.characters.append(target.name)
	target.player_id = player.name
	if target.player_name.is_empty():
		var current_character: MarbleCharacter = world.characters.get_node_or_null(
				player.current_character_id) as MarbleCharacter
		if current_character:
			target.player_name = current_character.player_name
	target._update_label()
	player.current_character_id = target.name
	Persistance.persist.emit(target)
	if player.has_persistent_identity:
		Persistance.persist.emit(player)

	if player.peer_id == 1:
		client.set_current_character(target.name)
	else:
		client.set_current_character.rpc_id(player.peer_id, target.name)
	return true


func _spawn(character: MarbleCharacter, parts: Array) -> void:
	if parts.size() < 2:  # must have at least /spawn <item>
		return

	var count: int = 1
	if parts.size() >= 3 and parts[2].is_valid_int():
		count = int(parts[2])

	var maturity_ratio: float = 0.0
	if parts.size() >= 4 and parts[3].is_valid_float():
		maturity_ratio = float(parts[3])

	var spawn_map: Dictionary = {
		"saw": _spawn_saws, "saws": _spawn_saws,
		"board": _spawn_boards, "boards": _spawn_boards,
		"log": _spawn_logs, "logs": _spawn_logs,
		"axe": _spawn_axe,
		"sword": _spawn_swords, "swords": _spawn_swords,
		"mob": _spawn_mob, "monster": _spawn_mob, "mobs": _spawn_mob, "monsters": _spawn_mob,
		"stone": _spawn_stones, "stones": _spawn_stones, "rock": _spawn_stones, "rocks": _spawn_stones,
		"acorn": _spawn_acorns, "acorns": _spawn_acorns,
		"bush": _spawn_bushes, "bushes": _spawn_bushes,
		"apple": _spawn_apples, "apples": _spawn_apples,
		"spring": func(_count: int, _center: Vector3) -> void: _spawn_spring(character),
		"character": func(c: int, p: Vector3) -> void: _spawn_characters(c, p),
		"char": func(c: int, p: Vector3) -> void: _spawn_characters(c, p),
		"characters": func(c: int, p: Vector3) -> void: _spawn_characters(c, p),
		"fence": _spawn_fence,
		"cant": _spawn_cants, "cants": _spawn_cants,
		"trinket": _spawn_trinkets, "trinkets": _spawn_trinkets,
	}

	var spawn_type: String = parts[1]
	match spawn_type:
		"tree", "trees":
			_spawn_trees(count, character.position, maturity_ratio, character)
		"monument", "warp":
			_spawn_warp_monument(character.position)
		_:
			if spawn_map.has(spawn_type):
				spawn_map[spawn_type].call(count, character.position)


func _get_random_vector(radius: float, center: Vector3) -> Vector3:
	#var rng = RandomNumberGenerator.new()
	var r: float = radius * sqrt(randf())
	var theta: float = randf() * 2 * PI
	var x: float = center.x + r * cos(theta)
	var z: float = center.z + r * sin(theta)
	var y: float = world.get_ground_y(x, z)
	return Vector3(x, y, z)


func _spawn_warp_monument(center: Vector3) -> void:
	var m: WarpMonument = WarpMonument.SCENE.instantiate()
	#WARP_MONUMENT_SCENE.instantiate()
	m.name = m.name + "%010d" % randi()
	m.add_child(m.age)
	#var chunk = chunks.get_chunk(center)
	var y: float = randf_range(0, PI)
	#print("y:", y) # Debug

	m.rotation.y = y
	var p: Vector3 = _get_random_vector(10, center)

	m.position = p
	world.warp_monuments.add_child(m)


func _spawn_acorns(count: int, center: Vector3) -> void:
	count = clampi(count, 1, 100)
	for i: int in count:
		var acorn: Acorn = Acorn.get_scene().instantiate()
		acorn.name = acorn.name + "%010d" % randi()
		world.flora.add_child(acorn)
		acorn.global_position = _get_random_vector(10, center)
		#var chunk = chunks.get_chunk(acorn.global_position)


func _spawn_bushes(count: int, center: Vector3) -> void:
	count = clampi(count, 1, 100)
	for i: int in count:
		var bush: MarbleBush = MarbleBush.SCENE.instantiate()
		bush.name = bush.name + "%010d" % randi()
		bush.position = _get_random_vector(10, center)
		#var chunk = chunks.get_chunk(bush.global_position)
		world.flora.add_child(bush)


func _spawn_axe(count: int, center: Vector3) -> void:
	count = clampi(count, 1, 100)
	for i: int in count:
		var axe: Axe = Axe.SCENE.instantiate()
		axe.name = axe.name + "%010d" % randi()
		axe.position = _get_random_vector(1, center)

		axe.ready.connect(axe.load_post_ready.bind({}))
		#var chunk = chunks.get_chunk(tree.global_position)
		world.items.add_child(axe)


func _spawn_swords(count: int, center: Vector3) -> void:
	count = clampi(count, 1, 100)
	for i: int in count:
		var sword: Sword = Sword.get_scene().instantiate()
		sword.name = sword.name + "%010d" % randi()
		sword.position = _get_random_vector(1, center)
		sword.ready.connect(sword.load_post_ready.bind({}))
		world.items.add_child(sword)


func _spawn_trees(count: int, center: Vector3, maturity_ratio: float=0.0, character: MarbleCharacter=null) -> void:
	count = clampi(count, 1, 100)
	var max_maturity_ratio: float = 1.0 if maturity_ratio <= 0.0 else maturity_ratio
	var random_maturity_ratio: float = randf() * max_maturity_ratio

	var existing_trees: Array[MarbleTree] = []
	for node: Node in world.flora.get_children():
		if node is MarbleTree:
			existing_trees.append(node)

	for i: int in count:
		var pos: Vector3
		if count == 1 and character != null:
			var forward: Vector3 = -character.transform.basis.z.normalized()
			pos = center + (forward * 4.0)
			pos.y = world.get_ground_y(pos.x, pos.z)
		else:
			pos = _get_random_vector(10 + count, center)

		for attempt: int in 50:
			var too_close: bool = false
			for tree_node: MarbleTree in existing_trees:
				if pos.distance_to(tree_node.position) < 5.0:
					too_close = true
					break
			if not too_close:
				break
			pos = _get_random_vector(10 + count, center)

		var tree: MarbleTree = MarbleTree.SCENE.instantiate()
		tree.name = tree.name + "%010d" % randi()
		#TODO do this more righter
		tree.position = pos

		tree.ready.connect(tree.load_post_ready.bind({
			"age": tree.maturity * random_maturity_ratio,
			"turn": (tree.maturity * random_maturity_ratio) / MarbleAge.SECONDS_IN_TURN
		}))


		#var chunk = chunks.get_chunk(tree.global_position)
		world.flora.add_child(tree)
		existing_trees.append(tree)


func spawn_log(p_position: Vector3, p_scale: float) -> MarbleLog:
	var l: MarbleLog = _load_packed_scene("res://src/log/log.tscn").instantiate() as MarbleLog
	l.name = l.name + "%010d" % randi()
	l.position = p_position
	l.log_scale = p_scale

	l.ready.connect(l.load_post_ready.bind({}))
	#var chunk = chunks.get_chunk(tree.global_position)
	world.flora.add_child(l)

	l.freeze = false
	l.apply_torque_impulse(Vector3(1, 0, 0))
	return l


func spawn_stump(p_position: Vector3, maturity_ratio: float=1.0) -> void:
	var stump: Stump = Stump.SCENE.instantiate()
	stump.name = stump.name + "%010d" % randi()
	stump.position = p_position
	stump.stump_scale = maturity_ratio
	#stump.ready.connect(func() -> void:
	#stump.age.age = stump.maturity * maturity_ratio
	#)
	#var chunk = chunks.get_chunk(tree.global_position)
	world.flora.add_child(stump)


func spawn_cant(p_transform: Transform3D, _p_scale: float) -> Cant:
	var c: Cant = Cant.SCENE.instantiate()
	c.name = c.name + "%010d" % randi()
	c.transform = p_transform
	#c.log_scale = p_scale

	#c.ready.connect(c.load_post_ready.bind({}))
	#var chunk = chunks.get_chunk(tree.global_position)
	world.flora.add_child(c)

	c.freeze = false
	return c


func _spawn_cant(p_position: Vector3) -> Cant:
	var b: Cant = Cant.SCENE.instantiate()
	b.name = b.name + "%010d" % randi()
	b.position = p_position
	#c.log_scale = p_scale

	#c.ready.connect(c.load_post_ready.bind({}))
	#var chunk = chunks.get_chunk(tree.global_position)
	world.flora.add_child(b)

	b.freeze = false
	return b


func _spawn_cants(count: int, p_position: Vector3) -> void:
	count = clampi(count, 1, 100)
	for i: int in count:
		var b: Cant = Cant.SCENE.instantiate()
		b.name = b.name + "%010d" % randi()
		b.position = p_position
		#c.log_scale = p_scale

		#c.ready.connect(c.load_post_ready.bind({}))
		#var chunk = chunks.get_chunk(tree.global_position)
		world.flora.add_child(b)

		b.freeze = false


func _spawn_boards(count: int, center: Vector3) -> void:
	count = clampi(count, 1, 100)
	for i: int in count:
		var b: Board = Board.SCENE.instantiate()
		b.name = b.name + "%010d" % randi()
		b.position = _get_random_vector(2 + count, center)
		#c.log_scale = p_scale

		#c.ready.connect(c.load_post_ready.bind({}))
		#var chunk = chunks.get_chunk(tree.global_position)
		world.flora.add_child(b)

		b.freeze = false


func spawn_board(p_transform: Transform3D, _p_scale: float) -> Board:
	var b: Board = Board.SCENE.instantiate()
	b.name = b.name + "%010d" % randi()
	b.transform = p_transform
	#c.log_scale = p_scale

	#c.ready.connect(c.load_post_ready.bind({}))
	#var chunk = chunks.get_chunk(tree.global_position)
	world.flora.add_child(b)

	b.freeze = false
	return b


func _spawn_apples(count: int, center: Vector3) -> void:
	count = clampi(count, 1, 10000)
	for i: int in count:
		var apple: Apple3D = Apple3D.SCENE.instantiate()
		apple.name = apple.name + "%010d" % randi()
		apple.position = _get_random_vector(10, center)
		#var chunk = chunks.get_chunk(tree.global_position)
		world.flora.add_child(apple)


func _spawn_saws(count: int, center: Vector3) -> void:
	count = clampi(count, 1, 100)
	for i: int in count:
		var l: Saw = Saw.SCENE.instantiate()
		l.name = l.name + "%010d" % randi()
		l.position = _get_random_vector(10, center)
		#var chunk = chunks.get_chunk(tree.global_position)
		world.items.add_child(l)


func _spawn_logs(count: int, center: Vector3) -> void:
	count = clampi(count, 1, 100)
	for i: int in count:
		var l: MarbleLog = _load_packed_scene("res://src/log/log.tscn").instantiate() as MarbleLog
		l.name = l.name + "%010d" % randi()
		l.position = _get_random_vector(10, center)
		#var chunk = chunks.get_chunk(tree.global_position)
		world.flora.add_child(l)


func _spawn_stones(quantity: int, p: Vector3) -> void:
	print('_spawn_stones')
	quantity = clampi(quantity, 1, 100)
	for i: int in quantity:
		var stone: Stone = Stone.SCENE.instantiate()
		stone.name = stone.name + "%010d" % randi()
		stone.position = _get_random_vector(10, p)
		#var chunk: Chunk = chunks.get_chunk(stone.global_position)
		world.terra.add_child(stone)


func _spawn_spring(character: MarbleCharacter) -> void:
	var spring: Spring = Spring.SCENE.instantiate()
	spring.name = spring.name + "%010d" % randi()

	var forward: Vector3 = -character.global_transform.basis.z.normalized()
	var spawn_position: Vector3 = character.global_position + (forward * 4.0)
	spawn_position.y = world.get_ground_y(spawn_position.x, spawn_position.z)
	spring.position = spawn_position
	world.terra.add_child(spring)
	Persistance.persist.emit.call_deferred(spring)


func _spawn_mob(count: int, center: Vector3) -> void:
	for i: int in count:
		var mob: Monster = Monster.SCENE.instantiate()
		mob.name = mob.name + "%010d" % randi()
		#var chunk = chunks.get_chunk(center)
		var y: float = randf_range(0, PI)
		#print("y:", y) # Debug

		mob.rotation.y = y
		mob.position = _get_random_vector(10, center)
		world.fauna.add_child(mob)


## peer_id from multiplayer_peer
## player_id Steam:steam_id
func _create_player(peer_id: int, player_id: String, persistent_identity: bool) -> Player:
	var p: Player = Player.get_scene().instantiate()
	p.peer_id = peer_id
	p.name = player_id
	p.has_persistent_identity = persistent_identity
	var c: MarbleCharacter = _create_character()
	c.player_id = player_id
	p.characters.append(c.name)
	p.current_character_id = c.name
	#c.set_multiplayer_authority(peer_id)

	players.add_child(p)
	connected_players[peer_id] = p
	if persistent_identity:
		Persistance.persist.emit.call_deferred(p)

	return p


func get_steam_id(peer_id: int) -> int:
	var peer: SteamMultiplayerPeer = multiplayer.multiplayer_peer as SteamMultiplayerPeer
	if not peer:
		return 0
	return peer.get_steam_id_for_peer_id(peer_id)


func _get_local_steam_id() -> int:
	return Steam.getSteamID()


## Steam IDs survive peer reassignment; ENet peer IDs are only session-scoped identities.
func _get_session_player_id(peer_id: int) -> String:
	if _session_player_ids.has(peer_id):
		return str(_session_player_ids[peer_id])
	var random_bytes: PackedByteArray = Crypto.new().generate_random_bytes(16)
	var player_id: String = "Session_%s_%s" % [peer_id, random_bytes.hex_encode()]
	_session_player_ids[peer_id] = player_id
	return player_id


func _get_player_identity(peer_id: int) -> Dictionary:
	var player_id: String
	var display_name: String = "Player_%s" % peer_id
	var persistent_identity: bool = false
	if use_steam:
		var steam_id: int = get_steam_id(peer_id)
		if steam_id == 0 and peer_id == 1:
			steam_id = _get_local_steam_id()
		if steam_id == 0:
			player_id = _get_session_player_id(peer_id)
		else:
			persistent_identity = true
			player_id = "Steam_%s" % steam_id
			if Steam.isSteamRunning():
				display_name = Steam.getFriendPersonaName(steam_id)
				if display_name.is_empty():
					display_name = "Player_%s" % peer_id
	else:
		player_id = _get_session_player_id(peer_id)
	return {
		"player_id": player_id,
		"display_name": display_name,
		"persistent_identity": persistent_identity,
	}


## peer_id from multiplayer_peer, 1 for host
func _on_peer_connected(peer_id: int=1) -> void:
	var identity: Dictionary = _get_player_identity(peer_id)
	var player_id: String = identity.player_id
	var p: Player = players.get_node_or_null(player_id) as Player
	if not p:
		p = _create_player(peer_id, player_id, identity.persistent_identity)
	p.has_persistent_identity = identity.persistent_identity

	for old_peer_id: Variant in connected_players.keys():
		if connected_players[old_peer_id] == p:
			connected_players.erase(old_peer_id)
	p.peer_id = peer_id
	connected_players[peer_id] = p

	var c: MarbleCharacter = world.characters.get_node_or_null(p.current_character_id) as MarbleCharacter
	if c and c.player_id != "" and c.player_id != p.name:
		c = null
	if not c:
		for character_id: String in p.characters:
			var saved_character: MarbleCharacter = world.characters.get_node_or_null(character_id) as MarbleCharacter
			if saved_character and (saved_character.player_id == "" or saved_character.player_id == p.name):
				c = saved_character
				break
	if not c:
		c = _create_character()
		p.characters.append(c.name)
	p.current_character_id = c.name
	if not p.characters.has(c.name):
		p.characters.append(c.name)
	c.player_id = p.name
	c.set_multiplayer_authority(peer_id, false)
	c.player_name = identity.display_name
	c._update_label()
	Persistance.persist.emit(c)
	if p.has_persistent_identity:
		Persistance.persist.emit(p)

	if peer_id == 1:
		client.set_current_character(p.current_character_id)
	elif multiplayer.has_multiplayer_peer():
		client.set_current_character.rpc_id(peer_id, p.current_character_id)
	_report_info_to_peers("Client connected: %s (%s), active character: %s" % [
		identity.display_name,
		player_id,
		c.name,
	])

func _on_peer_disconnected(peer_id: int) -> void:
	var p: Player = connected_players.get(peer_id) as Player
	connected_players.erase(peer_id)
	if not p or p.peer_id != peer_id:
		return
	_session_player_ids.erase(peer_id)

	p.peer_id = 0
	if p.has_persistent_identity:
		Persistance.persist.emit(p)
	var c: MarbleCharacter = world.characters.get_node_or_null(p.current_character_id) as MarbleCharacter
	if not c:
		return
	if c.get_multiplayer_authority() == peer_id:
		c.set_multiplayer_authority(1)
	if not c.player_name.is_empty() and (not c.player_name.begins_with("(") or not c.player_name.ends_with(")")):
		c.player_name = "(%s)" % c.player_name
	Persistance.persist.emit(c)
	c._update_label()


func _spawn_trinkets(count: int, center: Vector3) -> void:
	count = clampi(count, 1, 100)
	for i: int in count:
		var t: Trinket = Trinket.get_scene().instantiate()
		t.name = t.name + "%010d" % randi()
		t.position = _get_random_vector(10, center)
		#var chunk = chunks.get_chunk(tree.global_position)
		world.items.add_child(t)


func _spawn_fence(count: int, center: Vector3) -> void:
	count = clampi(count, 1, 100)
	for i: int in count:
		var l: Fence = Fence.SCENE.instantiate()
		l.name = l.name + "%010d" % randi()
		l.position = _get_random_vector(10, center)
		#var chunk = chunks.get_chunk(tree.global_position)
		world.terra.add_child(l)


func _spawn_characters(count: int, center: Vector3) -> void:
	count = maxi(count, 1)
	for i: int in count:
		var c: MarbleCharacter = _create_character()
		c.position = _get_random_vector(1*count, center)


func _create_character() -> MarbleCharacter:
	#debug("_create_character")
	var c: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	c.name = str(randi())
	var rand_x: float = randf_range(-100, 100)
	var rand_z: float = randf_range(-100, 100)
	c.position = Vector3(rand_x, world.get_ground_y(rand_x, rand_z), rand_z)
	var faction_types: Array[String] = FactionStatic.NAMES.slice(1)
	var random_faction: String = faction_types.pick_random()
	c.rotation.y = randf_range(0, TAU)
	world.characters.add_child(c)
	# c.faction.faction = random_faction
	c.faction._init_default_relations(random_faction)
	c._apply_color()
	Persistance.persist.emit(c)
	return c


func get_data() -> Dictionary:
	return {
		"name": name,
		"parent": str(get_parent().get_path()) if get_parent() else "",
		#"scene_file_path":get_scene_file_path(),
		#"players": var_to_str(players),
	}


#don't reference @onready vars
func load_pre_ready(_data: Dictionary) -> void:
	pass
#if "players" in node_data:
#players = str_to_var(node_data.players)


#can reference @onready vars now
func load_post_ready(_data: Dictionary) -> void:
	pass
