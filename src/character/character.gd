class_name MarbleCharacter
extends CharacterBody3D

#region static, enums, and consts
const CHAT_BUBBLE_SCENE: PackedScene = preload("res://src/chat_bubble/ChatBubble.tscn")

## Loaded lazily to avoid the character script importing its own scene while
## the scene is being parsed by gdUnit4.
static func get_scene() -> PackedScene:
	return load("res://src/character/character.tscn") as PackedScene

enum INTERACT {RIGHT, LEFT}

enum MODE {
##half the walk distance
##usually 15ft/round
	CROUCH = 1,
##single move action
##usually 30ft/round
	WALK = 2,
##this is the double move action
##usually 60ft/round
	HUSTLE = 4,
##not used?
	RUN = 6,
}

const STRINGS: Dictionary[MODE, String] = {
	MODE.CROUCH: "CROUCH",
	MODE.WALK: "WALK",
	MODE.HUSTLE: "HUSTLE",
	MODE.RUN: "RUN",
}

const SPEED_MULTIPLIER: float = 1.0 / 24.0
const JUMP_VELOCITY: float = 5.0
const MAX_CONTROLLED_WARP: int = 10

#endregion

## Emitted whenever the character's current health changes.
signal health_changed(previous_health: float, current_health: float)
## Emitted once when health reaches zero.
signal died
## Emitted after a queued action has been attempted, with its structured result.
signal action_finished(action: Action, result: Dictionary)

#region turn actions flags
#@export var move_action: bool = true
@export var standard_action: bool = true
@export var item_interaction: bool = true
@export var free_action: bool = true
#endregion

#region exports
## current actual warp speed
@export var warp_speed: int = 1:
	set = _set_warp_speed
@export var player_name: String
@export var flying: bool = false
@export var turn: int = 0:
	set = _set_turn
## The largest amount of damage this character can sustain.
@export_range(1.0, 10000.0, 1.0) var max_health: float = 100.0:
	set = _set_max_health
## Current damage capacity. It is always kept between zero and max_health.
@export_range(0.0, 10000.0, 1.0) var health: float = 100.0:
	set = _set_health
#endregion

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var mode: MODE = MODE.WALK # :

var speed: float = 30.0

##target warp speed
#var target_warp_speed: int = 1
##allowed maximum warp speed
#var max_warp_speed: int = 5000
##allowed minimum warp speed
#var min_warp_speed: int = 1

var _player_id: String = ""
var player_id: String:
	get:
		return _player_id
	set(value):
		_player_id = value
		if is_node_ready():
			_update_raycast_state()

var right_inventory: Node3D
var left_inventory: Node3D
var actions: Array[Action]

#region onready variables
@onready var label: Label3D = %Label3D
@onready var camera_pivot: Node3D = %CameraPivot
@onready var camera: Camera3D = %Camera3D
@onready var chat_bubbles: Node3D = %ChatBubbles
@onready var client: Client = get_node_or_null("/root/Game/Client") as Client
@onready var world: World = get_node_or_null("/root/Game/World") as World
@onready var warp_detector: WarpDetector = %WarpDetector
@onready var age: MarbleAge = %Age
@onready var faction: Faction = %Faction
@onready var raycast: CharacterRayCast = %RayCast3D
@onready var inventory_right_marker: Generic6DOFJoint3D = %InventoryRightMarker
@onready var inventory_left_marker: Generic6DOFJoint3D = %InventoryLeftMarker
@onready var character: MarbleCharacter = $"."
@onready var body_mesh: MeshInstance3D = %BodyMesh
@onready var health_indicator: Label3D = %HealthIndicator
#endregion


func debug(...args: Array) -> void:
	Debug.debug.emit(args)


#@rpc("call_local","authority")
func action_add(action: Action) -> void:
	var last_action: Action
	if not actions.is_empty():
		last_action = actions.back()
	if last_action and not last_action.failure_placeholder and last_action.equals(action):
		last_action.count += 1
		last_action.repeat = true
	else:
		if action.failure_queue_id.is_empty():
			action.failure_queue_id = str(action.get_instance_id())
		actions.append(action)
	if is_instance_valid(client):
		client.actions.update_actions()


#@rpc("any_peer","call_local")
func action_remove(index: int = 0) -> void:
	actions.remove_at(index)
	if is_instance_valid(client):
		client.actions.update_actions()


func action_repeat(index: int, toggled_on: bool) -> void:
	actions[index].repeat = toggled_on
	if not actions[index].repeat:
		actions[index].forever = false


func action_reorder(from: int, to: int) -> void:
	var item: Action = actions.pop_at(from)
	actions.insert(to, item)
	client.actions.update_actions()


func action_forever(index: int, toggled_on: bool) -> void:
	actions[index].forever = toggled_on


func action_count_changed(index: int, count: int) -> void:
	actions[index].count = count


func _ready() -> void:
	_apply_color()
	_update_label()
	_update_health_indicator()
	_update_raycast_state()


func _physics_process(delta: float) -> void:
	#if is_server():
	age.age = age.age + delta * warp_speed
	#@warning_ignore("narrowing_conversion")
	var new_turn: int = int(age.age / MarbleAge.SECONDS_IN_TURN) + 1
	if new_turn > turn:
		_start_turn(range(self.turn + 1, new_turn + 1))
		self.turn = new_turn

	if not character.is_on_floor():
		if not flying:
			var w_speed: float = min(warp_speed, MAX_CONTROLLED_WARP)
			character.velocity.y -= gravity * delta * (w_speed * w_speed)
		#not on floor and flying
		else:
			character.velocity.y = 0
	character.move_and_slide()


func _process(_delta: float) -> void:
	_update_health_indicator_visibility()


func is_server() -> bool:
	return multiplayer.is_server()


func _is_authorized_controller() -> bool:
	if not is_server():
		return false
	var peer_id: int = multiplayer.get_remote_sender_id()
	return peer_id == 0 or peer_id == get_multiplayer_authority()


func get_target() -> Object:
	var entity: Object = raycast.get_collider()
	return entity


#region interactions
func get_collision_point() -> Vector3:
	return raycast.get_collision_point()


##verbs the character can do
func get_subject_verbs() -> Array[Callable]:
	return [pick_up, transfer]


func get_indirect_object_verbs() -> Array[Callable]:
	return [transfer]


##verbs that can be done to the character
func get_object_verbs(subject_verbs: Array[Action.Verb]) -> Array[Callable]:
	var verbs: Array[Callable] = []
	if subject_verbs.has(Action.Verb.ATTACK):
		verbs.append(attack)
	if subject_verbs.has(Action.Verb.TRANSFER):
		verbs.append(transfer)
	return verbs


func can_perform_action(verb: Action.Verb) -> Dictionary:
	if verb == Action.Verb.ATTACK and not is_alive():
		return Action.make_result(false, [], Action.REASON_TARGET_UNAVAILABLE)
	return Action.make_result(true)


func attack(_hand: INTERACT, attackers: Array) -> Dictionary:
	if not is_server():
		return Action.make_result(false, [], Action.REASON_NOT_AUTHORITATIVE)
	if not is_alive():
		return Action.make_result(false, [], Action.REASON_TARGET_UNAVAILABLE)
	if attackers.is_empty() or not is_instance_valid(attackers[0]):
		return Action.make_result(false, [], Action.REASON_SUBJECT_UNAVAILABLE)
	var attacker: Object = attackers[0]
	if not attacker.has_method("get_attack_damage"):
		return Action.make_result(false, [], Action.REASON_VERB_UNAVAILABLE)
	var damage: float = attacker.call("get_attack_damage")
	if take_damage(damage) <= 0.0:
		return Action.make_result(false, [], Action.REASON_ACTION_FAILED)
	return Action.make_result(true, [self])


func transfer(hand: INTERACT, items: Array, receiver: MarbleCharacter) -> Dictionary:
	_handle_drop(hand)
	for item: Node in items:
		receiver.receive_item(item)
	return Action.make_result(true, items)


func receive_item(item: Node) -> void:
	var item_3d: Node3D = item as Node3D
	if not item_3d:
		return
	if item_3d is RigidBody3D:
		item_3d.freeze = false

	# Place received item in the first free hand (right preferred)
	if not right_inventory:
		right_inventory = item_3d
		right_inventory.global_position = inventory_right_marker.global_position
		inventory_right_marker.set_deferred("node_b", right_inventory.get_path())
		raycast.add_exception(right_inventory)
	elif not left_inventory:
		left_inventory = item_3d
		left_inventory.global_position = inventory_left_marker.global_position
		inventory_left_marker.set_deferred("node_b", left_inventory.get_path())
		raycast.add_exception(left_inventory)
	else:
		# Both hands full — drop the item nearby
		pass
		#item.global_position = character.global_position + character.transform.basis.z * -1.0


func pick_up(hand: INTERACT, entities: Array, collision_point: Vector3) -> Dictionary:
	#TODO pickup multiple things at once?!
	for entity: Object in entities:
		if entity is PhysicsBody3D:
			if entity is RigidBody3D:
				entity.freeze = false

			var hand_marker: Generic6DOFJoint3D
			if hand == INTERACT.RIGHT:
				right_inventory = entity
				hand_marker = inventory_right_marker
			else:
				left_inventory = entity
				hand_marker = inventory_left_marker

			# Move the object so the point of collision is at the hand marker, and align rotation with hand
			var local_collision_point: Vector3 = entity.to_local(collision_point)
			var target_transform: Transform3D = hand_marker.global_transform
			var entity_scale: Vector3 = entity.global_transform.basis.get_scale()
			if not entity_scale.is_equal_approx(Vector3.ONE):
				target_transform.basis = target_transform.basis.orthonormalized().scaled(entity_scale)
			var world_offset: Vector3 = target_transform.basis * local_collision_point
			target_transform.origin = hand_marker.global_position - world_offset
			entity.global_transform = target_transform
			# Delay setting node_b to ensure transform is applied
			hand_marker.set_deferred("node_b", entity.get_path())
			raycast.add_exception(entity)

			return Action.make_result(true, [entity])
	return Action.make_result(false, [], Action.REASON_TARGET_UNAVAILABLE)


func force_raycast_update() -> void:
	raycast.force_raycast_update()


func raycast_is_colliding() -> bool:
	return raycast.is_colliding()


## Player characters raycast continuously for target highlighting. NPCs only
## enable their raycast for the synchronous interaction query below.
func _update_raycast_state() -> void:
	raycast.set_raycast_active(is_player_controlled())


## Allows an NPC system to explicitly enable or disable continuous raycasting.
## Player-controlled characters remain enabled regardless of this argument.
func set_nonplayer_raycast_active(active: bool) -> void:
	if not is_player_controlled():
		raycast.set_raycast_active(active)


func _validate_action(action: Action) -> Dictionary:
	if not is_server():
		return Action.make_result(false, [], Action.REASON_NOT_AUTHORITATIVE)
	if not is_instance_valid(action.object) or not action.object is Node3D:
		return Action.make_result(false, [], Action.REASON_TARGET_UNAVAILABLE)
	var target: Node3D = action.object as Node3D
	if not target.is_inside_tree() or target.is_queued_for_deletion():
		return Action.make_result(false, [], Action.REASON_TARGET_UNAVAILABLE)

	var expected_subject: Object = self
	var hand_item: Node3D = right_inventory if action.hand == INTERACT.RIGHT else left_inventory
	if is_instance_valid(hand_item) and hand_item.has_method("get_subject_verbs"):
		expected_subject = hand_item
	if action.subject != expected_subject:
		return Action.make_result(false, [], Action.REASON_SUBJECT_UNAVAILABLE)

	if not expected_subject.has_method("get_subject_verbs") or not target.has_method("get_object_verbs"):
		return Action.make_result(false, [], Action.REASON_VERB_UNAVAILABLE)
	var subject_verbs: Array[Callable] = expected_subject.get_subject_verbs()
	var subject_verb_available: bool = subject_verbs.any(
		func(verb: Callable) -> bool: return verb.get_method() == action.subject_verb.get_method()
	)
	if not subject_verb_available:
		return Action.make_result(false, [], Action.REASON_VERB_UNAVAILABLE)
	var subject_verb_ids: Array[Action.Verb] = []
	for verb: Callable in subject_verbs:
		subject_verb_ids.append(Action.get_verb_from_method(verb.get_method()))
	var object_verbs: Array[Callable] = target.get_object_verbs(subject_verb_ids)
	var object_verb_available: bool = object_verbs.any(
		func(verb: Callable) -> bool: return verb.get_method() == action.object_verb.get_method()
	)
	if not object_verb_available:
		return Action.make_result(false, [], Action.REASON_VERB_UNAVAILABLE)

	var interaction_position: Vector3 = target.global_position
	if action.has_interaction_point:
		interaction_position = target.to_global(action.interaction_point)
	if raycast.global_position.distance_to(interaction_position) > raycast.target_position.length():
		return Action.make_result(false, [], Action.REASON_OUT_OF_RANGE)
	if Action.get_verb_from_method(action.subject_verb.get_method()) == Action.Verb.ATTACK:
		if not action.subject.has_method("get_attack_range"):
			return Action.make_result(false, [], Action.REASON_VERB_UNAVAILABLE)
		var attack_range: float = action.subject.call("get_attack_range")
		if global_position.distance_to(interaction_position) > attack_range:
			return Action.make_result(false, [], Action.REASON_OUT_OF_RANGE)
	return Action.make_result(true)


func _action_feedback_peer_id() -> int:
	if not is_server() or not is_player_controlled():
		return 0
	var peer_id: int = get_multiplayer_authority()
	return peer_id if peer_id > 0 else 0


func _should_send_action_feedback(action: Action, result: Dictionary, failure_state: Dictionary) -> bool:
	if result.get("success", false):
		return action.set_failure_state({})
	return action.set_failure_state(failure_state)


func _find_action_by_failure_id(action_id: String) -> Action:
	for action: Action in actions:
		if action.failure_queue_id == action_id:
			return action
	return null


func _publish_action_result(action: Action, result: Dictionary) -> void:
	var peer_id: int = _action_feedback_peer_id()
	if peer_id == 0:
		return
	var action_index: int = actions.find(action)
	var action_id: String = action.failure_queue_id
	if action_id.is_empty():
		if action_index >= 0:
			action_id = str(action.get_instance_id())
		else:
			action_id = action.get_failure_key()
			action.failure_queue_id = action_id
	var tracked_action: Action = action
	if action_index < 0:
		var existing_action: Action = _find_action_by_failure_id(action_id)
		if existing_action:
			tracked_action = existing_action
			action_index = actions.find(tracked_action)
		elif not result.get("success", false):
			action.failure_placeholder = true
			actions.append(action)
			action_index = actions.find(action)
	var goal_label: String = "target"
	if is_instance_valid(action.object):
		goal_label = str(action.object.get("name"))
	var verb: String = str(action.subject_verb.get_method()).capitalize()
	var action_label: String = "%s %s" % [verb, goal_label]
	var active: bool = not result.get("success", false)
	var failure_state: Dictionary = {}
	if active:
		failure_state = {
			"action_label": action_label,
			"goal_label": goal_label,
			"message": Action.get_failure_message(str(result.get("reason", ""))),
			"failure_type": str(result.get("failure_type", Action.FAILURE_TYPE_TEMPORARY)),
			"reason": str(result.get("reason", Action.REASON_ACTION_FAILED)),
		}
	if not _should_send_action_feedback(tracked_action, result, failure_state):
		return
	if (
		tracked_action.failure_placeholder
		and is_instance_valid(client)
		and client.current_character == self
	):
		client.actions.update_actions()
	_route_action_feedback(peer_id, action_id, action_index, failure_state)
	if (
		result.get("success", false)
		and tracked_action.failure_placeholder
		and actions.has(tracked_action)
	):
		actions.remove_at(action_index)
		if is_instance_valid(client) and client.current_character == self:
			client.actions.update_actions()


func _route_action_feedback(
		peer_id: int,
		action_id: String,
		action_index: int,
		failure_state: Dictionary
) -> void:
	if not is_instance_valid(client):
		return
	if multiplayer.has_multiplayer_peer():
		client.update_action_feedback.rpc_id(peer_id, action_id, action_index, failure_state)
	elif peer_id == multiplayer.get_unique_id():
		client.update_action_feedback(action_id, action_index, failure_state)


func _should_consume_action_attempt(result: Dictionary) -> bool:
	return result.get("success", false) or result.get(
		"failure_type", Action.FAILURE_TYPE_INVALID
	) != Action.FAILURE_TYPE_TEMPORARY


## client calls this. it does not run locally
@rpc("any_peer")
func interact(hand: INTERACT = INTERACT.RIGHT) -> void:
	if not _is_authorized_controller():
		return

	# NPC raycasts are normally disabled. Enable one only long enough to query
	# the interaction target, then return it to its previous state.
	var raycast_was_active: bool = raycast.enabled
	if not raycast_was_active:
		raycast.enabled = true
	force_raycast_update()

	var did_action: bool = false
	# 1. Check for interaction targets first
	if raycast_is_colliding():
		var collision_point: Vector3 = get_collision_point()
		var object: Object = get_target()

		if object.has_method("get_object_verbs"):
			var subject: Object = self

			if hand == INTERACT.RIGHT:
				if right_inventory and right_inventory.has_method("get_subject_verbs"):
					subject = right_inventory
			elif hand == INTERACT.LEFT:
				if left_inventory and left_inventory.has_method("get_subject_verbs"):
					subject = left_inventory
			if subject.has_method("get_subject_verbs"):
				var subject_verbs: Array[Callable] = subject.get_subject_verbs()

				var subject_verb_ids: Array[Action.Verb] = []
				for subject_verb: Callable in subject_verbs:
					subject_verb_ids.append(Action.get_verb_from_method(subject_verb.get_method()))
				var object_verbs: Array = object.get_object_verbs(subject_verb_ids)

				did_action = object_verbs.any(func(object_verb: Callable) -> bool:
					#print(object_verb.get_method())
					return subject_verbs.any(func(subject_verb: Callable) -> bool: # print(subject_verb.get_method())
						if object_verb.get_method() == subject_verb.get_method():
							var feedback_action: Action = Action.new(
								hand, subject, subject_verb, object, object_verb, null, Callable()
							)
							if Action.get_verb_from_method(subject_verb.get_method()) == Action.Verb.PICK_UP:
								# Directly call pick_up with collision info, bypassing action queue for this specific case
								var result: Dictionary = pick_up(hand, [object], collision_point)
								_publish_action_result(feedback_action, result)
								standard_action = false
							elif Action.get_verb_from_method(subject_verb.get_method()) == Action.Verb.TRANSFER:
								var result: Dictionary = transfer(hand, [subject], object)
								_publish_action_result(feedback_action, result)
								standard_action = false
							else:
								print(subject_verb.get_method())
								var indirect_object: Object = null
								var indirect_object_verb: Callable
								var action: Action = Action.new(hand,
										subject, subject_verb,
										object, object_verb,
										indirect_object, indirect_object_verb,
										Callable(self, "_validate_action"))
								if object is Node3D:
									action.interaction_point = object.to_local(collision_point)
									action.has_interaction_point = true
								action_add(action)
								do_actions()
							return true
						return false
					))
	#print(did_action)

	if not did_action:
		_handle_drop(hand)

	if not raycast_was_active:
		raycast.enabled = false


func _handle_drop(hand: INTERACT) -> void:
	if hand == INTERACT.RIGHT and right_inventory:
		if right_inventory is RigidBody3D:
			right_inventory.freeze = false
		#remove_collision_exception_with(right_inventory)
		raycast.remove_exception(right_inventory)
		right_inventory = null
		inventory_right_marker.node_b = NodePath()
		inventory_right_marker.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT, 0)
		inventory_right_marker.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT, 0)
		inventory_right_marker.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT, 0)

	elif hand == INTERACT.LEFT and left_inventory:
		if left_inventory is RigidBody3D:
			left_inventory.freeze = false
		#remove_collision_exception_with(left_inventory)
		raycast.remove_exception(left_inventory)
		left_inventory = null
		inventory_left_marker.node_b = NodePath()
		inventory_left_marker.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT, 0)
		inventory_left_marker.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT, 0)
		inventory_left_marker.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_EQUILIBRIUM_POINT, 0)
#endregion

func _set_turn(value: int) -> void:
	if label and value != turn:
		_update_label()
	turn = value


func _set_max_health(value: float) -> void:
	var previous_max_health: float = max_health
	max_health = maxf(value, 1.0)
	if is_equal_approx(previous_max_health, max_health):
		return
	if health > max_health:
		health = max_health
	_update_health_indicator()
	if is_instance_valid(client):
		client._on_character_max_health_changed(self)


func _set_health(value: float) -> void:
	var previous_health: float = health
	health = clampf(value, 0.0, max_health)
	if is_equal_approx(previous_health, health):
		return

	health_changed.emit(previous_health, health)
	_update_health_indicator()
	if is_instance_valid(client):
		client._on_character_health_changed(self, previous_health, health)
	if previous_health > 0.0 and is_zero_approx(health):
		died.emit()


## Applies a non-negative amount of damage and returns the damage actually dealt.
func take_damage(amount: float) -> float:
	if not is_server() or amount <= 0.0 or not is_alive():
		return 0.0
	var previous_health: float = health
	health -= amount
	return previous_health - health


## Restores a non-negative amount of health and returns the health actually restored.
func heal(amount: float) -> float:
	if not is_server() or amount <= 0.0 or not is_alive():
		return 0.0
	var previous_health: float = health
	health += amount
	return health - previous_health


func is_alive() -> bool:
	return health > 0.0


func _update_health_indicator() -> void:
	if not health_indicator:
		return
	var health_text: String = "HP %s / %s" % [
		_format_health_value(health),
		_format_health_value(max_health),
	]
	health_indicator.text = "DEFEATED\n%s" % health_text if not is_alive() else health_text


func _update_health_indicator_visibility() -> void:
	if not health_indicator:
		return
	health_indicator.visible = (
		not is_alive()
		or is_instance_valid(client) and client.should_show_health_indicator(self)
	)


func _format_health_value(value: float) -> String:
	var rounded_value: float = roundf(value)
	return str(int(rounded_value)) if is_equal_approx(value, rounded_value) else "%.1f" % value


func calculate_warp() -> void:
	var closest: WarpMonument = null
	var closest_dist_sq: float = INF
	for key: Variant in warp_detector.warp_monuments:
		var w: WarpMonument = warp_detector.warp_monuments[key]
		var dist_sq: float = w.position.distance_squared_to(character.position)
		if dist_sq < closest_dist_sq:
			closest = w
			closest_dist_sq = dist_sq

	var new_warp_speed: int = 1
	if closest:
		#TODO scale the warp within a bubble, maybe
		#*(1-(closest_distance/closest.radius))
		new_warp_speed = closest.warp_speed

	if warp_speed != new_warp_speed:
		warp_speed = new_warp_speed


@rpc("any_peer", "call_local")
func server_jump() -> void:
	if not _is_authorized_controller():
		return
	if character.is_on_floor() and warp_speed <= MAX_CONTROLLED_WARP:
		character.velocity.y = JUMP_VELOCITY * min(warp_speed, MAX_CONTROLLED_WARP)
	elif flying:
		character.velocity.y = JUMP_VELOCITY * min(warp_speed, MAX_CONTROLLED_WARP)


@rpc("any_peer", "call_local")
func server_fly() -> void:
	if not _is_authorized_controller():
		return
	#stop flying
	if flying:
		flying = false
		return

	if not character.is_on_floor() and warp_speed <= MAX_CONTROLLED_WARP:
		if not flying:
			flying = true

#velocity.y = JUMP_VELOCITY * warp_speed


#this the function that runs on all the peers that only the server can call
@rpc("authority", "call_local", "reliable", 1)
func chat_bubble(message: String) -> void:
	var bubble: Bubble = CHAT_BUBBLE_SCENE.instantiate()
	bubble.text = message
	chat_bubbles.add_child(bubble)


#TODO make this take multiple turns
func _start_turn(_turns: Array) -> void:
	#print('starting turn %.f'%turn)
	self.standard_action = true
	do_actions()


#this is called on the server
func do_actions() -> void:
	if actions.size() > 0 and standard_action:
		var action_index: int = 0
		while action_index < actions.size() and actions[action_index].failure_placeholder:
			action_index += 1
		if action_index >= actions.size():
			return
		var a: Action = actions[action_index]
		print(a.subject_verb.get_method())
		var result: Dictionary = a.do()
		action_finished.emit(a, result)
		_publish_action_result(a, result)

		if not result.get("success", false) and _should_consume_action_attempt(result):
			a.failure_placeholder = true
			a.repeat = false
			a.forever = false
			a.count = 1
		elif not a.forever and result.get("success", false):
			a.count -= 1

		if a.count <= 0:
			action_remove(action_index)

		if is_instance_valid(client) and client.current_character == self:
			client.actions.update_actions()
		#debug('chop')
		standard_action = false


@rpc("any_peer", "call_local")
func server_set_mode(new_mode: int) -> void:
	if not _is_authorized_controller():
		return
	if new_mode in [MODE.WALK, MODE.HUSTLE, MODE.CROUCH, MODE.RUN]:
		mode = new_mode as MODE


@rpc("any_peer", "call_local")
func server_move(d: Vector2) -> void:
	if not _is_authorized_controller():
		return
	var direction: Vector3 = (character.transform.basis.x * d.x + character.transform.basis.z * d.y).normalized()
	var min_warp_speed: int = min(warp_speed, MAX_CONTROLLED_WARP)
	var move_speed: float = mode * SPEED_MULTIPLIER * speed * min_warp_speed

	if direction:
		character.velocity.x = direction.x * move_speed
		character.velocity.z = direction.z * move_speed
	else:
		character.velocity.x = move_toward(character.velocity.x, 0, move_speed)
		character.velocity.z = move_toward(character.velocity.z, 0, move_speed)
#if !is_zero_approx(velocity.x) or !is_zero_approx(velocity.z):
#set_action({"move": mode})
#play_animation.rpc("walking")
#if mode in [MODE.HUSTLE, MODE.RUN]:
#set_action({"action": STRINGS[mode]})
#else:
#TODO animation state machine so that walk and crouch can play at the same time
#play_animation.rpc("RESET")


@rpc("any_peer")
func server_warp(value: int) -> void:
	if not _is_authorized_controller():
		return
	if value < 1 or value > MAX_CONTROLLED_WARP:
		return
	warp_speed = value
	Persistance.persist.emit(self)


func _set_warp_speed(w: int) -> void:
	warp_speed = w
	_update_label()


@rpc("any_peer", "call_local")
func server_turn(value: Vector2) -> void:
	if not _is_authorized_controller():
		return
	character.rotate_y(-value.x * .005)


func camera_zoom(scroll_amount: float) -> void:
	var distance: float = max(camera.position.length(), 2.0)
	var direction: Vector3 = camera.transform.basis.z
	camera.position += direction * scroll_amount * .1 * distance
	# make sure camera doesn't go in front of character
	camera.position.z = max(camera.position.z, 0)


func _rotate_camera(value: Vector2) -> void:
	camera_pivot.rotate_x(-value.y * .005)
	camera_pivot.rotation.x = clamp(camera_pivot.rotation.x, -PI / 2, PI / 2)

#region persistence functions
func get_data() -> Dictionary:
	var persisted_player_id: String = player_id
	if (
		player_id.begins_with("Session_")
		or player_id.begins_with("ENet_")
		or player_id.begins_with("SteamPeer_")
	):
		persisted_player_id = ""
	return {
		"name": name,
		"parent": str(get_parent().get_path()) if get_parent() else "",
		"scene_file_path": get_scene_file_path(),
		"player_id": persisted_player_id,
		"player_name": player_name,
		"warp_speed": warp_speed,
		"max_health": max_health,
		"health": health,
		"age": age.age,
		"turn": turn,
		"transform": var_to_str(character.transform),
		"faction_from": var_to_str(faction._from_factions),
		"faction_relations": var_to_str(faction._relations),
		"left_inventory": left_inventory.name if left_inventory else StringName(""),
		"right_inventory": right_inventory.name if right_inventory else StringName(""),
	}


#don't reference @onready vars
func load_pre_ready(data: Dictionary) -> void:
	if "transform" in data:
		transform = str_to_var(data.transform)

	if "player_id" in data:
		player_id = data.player_id

	if "max_health" in data:
		max_health = data.max_health
	if "health" in data:
		health = data.health


#can reference @onready vars now
func load_post_ready(data: Dictionary) -> void:
	if "age" in data:
		age.age = data.age

	if "faction_relations" in data:
		faction._relations = str_to_var(data.faction_relations)
	if "faction_from" in data:
		faction.set_from_factions(str_to_var(data.faction_from))
	_apply_color()
	_update_label()

	if "left_inventory" in data and data.left_inventory:
		var f: Callable = func(child: Node) -> void:
			if child.name == data.left_inventory:
				left_inventory = child
				#add_collision_exception_with(left_inventory)
				raycast.add_exception(left_inventory)
				inventory_left_marker.node_b = left_inventory.get_path()
		#world.items.child_entered_tree.disconnect(f)

		var l: Node = world.find_child(data.left_inventory, true, false)

		if l: f.call(l)
		else: world.items.child_entered_tree.connect(f)

	if "right_inventory" in data and data.right_inventory:
		var f: Callable = func(child: Node) -> void:
			if child.name == data.right_inventory:
				right_inventory = child
				#add_collision_exception_with(right_inventory)
				raycast.add_exception(right_inventory)
				inventory_right_marker.node_b = right_inventory.get_path()
		#world.items.child_entered_tree.disconnect(f)

		var r: Node = world.find_child(data.right_inventory, true, false)

		if r: f.call(r)
		else: world.items.child_entered_tree.connect(f)
#endregion


func is_player_controlled() -> bool:
	return player_id != "" and player_id != null


func _apply_color() -> void:
	if not body_mesh:
		return

	if not (body_mesh.material_override is ShaderMaterial):
		return

	# Keep the faction names and shader suffixes in the same order as the
	# relation/color tables. Relations are keyed by the faction's string name.
	var faction_keys: Array[String] = FactionStatic.NAMES

	var suffix_names: Array[String] = ["none", "red", "blue", "green", "yellow", "purple"]

	# Create a helper array of Dictionaries so we can sort factions alongside their data
	var active_factions: Array[Dictionary] = []
	var total: float = 0.0

	for i: int in faction_keys.size():
		var f: String = faction_keys[i]
		var val: float = faction.get_relation(f)
		var positive_val: float = maxf(val, 0.0)

		total += positive_val

		active_factions.append({
			"key_index": i,
			"suffix": suffix_names[i],
			"value": positive_val
		})

	# Sort the array in descending order based on the faction's value
	# The faction with the largest value will move to index 0 (the top of the capsule)
	active_factions.sort_custom(func(a, b) -> bool: return a["value"] > b["value"])

	# Fallback if there is zero positive relationship data anywhere
	if total <= 0.0:
		for faction_data: Dictionary in active_factions:
			body_mesh.set_instance_shader_parameter("band_" + faction_data["suffix"], Vector2(0.0, 0.0))
		return

	# Calculate cutoffs based on the newly sorted order
	var cumulative: float = 0.0
	for faction_data: Dictionary in active_factions:
		var proportion: float = faction_data["value"] / total
		cumulative += proportion

		# Send the calculated cutoff data directly to the specific uniform name
		body_mesh.set_instance_shader_parameter("band_" + faction_data["suffix"],
				Vector2(cumulative, faction_data["value"]))


func get_faction_name() -> String:
	return FactionStatic.get_faction_name(faction.get_primary_faction())


func _update_label() -> void:
	if label:
		label.text = "%s [%s] (x%.f)\n turn %.f" % [player_name, get_faction_name(), warp_speed, turn]
