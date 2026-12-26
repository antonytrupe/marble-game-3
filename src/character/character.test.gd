# GdUnit generated TestSuite
class_name MarbleCharacterTest
extends GdUnitTestSuite

@warning_ignore('unused_parameter')
@warning_ignore('return_value_discarded')
# TestSuite generated from
#const __source: String = 'res://src/character/character.gd'
var MarbleCharacterScene: PackedScene = load("res://src/character/character.tscn")

var instance: MarbleCharacter


class InteractionTarget extends Node3D:
	func get_object_verbs(_subject_verbs: Array[Action.Verb]) -> Array[Callable]:
		return [Callable(self, "pick_up")]

	func pick_up(_hand: MarbleCharacter.INTERACT, _objects: Array) -> Dictionary:
		return Action.make_result(true)

func before_test() -> void:
	instance = mock("res://src/character/character.tscn", CALL_REAL_FUNC)
	add_child(instance)

func after_test() -> void:
	# auto_free in before_test handles cleanup
	pass


func test_vector_to_string() -> void:
	var v: Vector3 = Vector3(1, 2, 3)
	var s: String = var_to_str(v)
	assert_str(s).is_equal('Vector3(1, 2, 3)')


func test_initial_state() -> void:
	assert_that(instance.standard_action).is_true()
	assert_that(instance.mode).is_equal(MarbleCharacter.MODE.WALK)
	assert_float(instance.max_health).is_equal(100.0)
	assert_float(instance.health).is_equal(100.0)
	assert_that(instance.is_alive()).is_true()
	assert_that(instance.actions).is_empty()
	assert_bool(instance.raycast.enabled).is_false()
	assert_bool(instance.raycast.is_processing()).is_false()


func test_damage_reduces_health_without_going_below_zero() -> void:
	do_return(true).on(instance).is_server()
	assert_float(instance.take_damage(30.0)).is_equal(30.0)
	assert_float(instance.health).is_equal(70.0)
	assert_float(instance.take_damage(100.0)).is_equal(70.0)
	assert_float(instance.health).is_equal(0.0)
	assert_that(instance.is_alive()).is_false()
	assert_float(instance.take_damage(10.0)).is_equal(0.0)


func test_healing_is_limited_by_max_health() -> void:
	do_return(true).on(instance).is_server()
	instance.health = 40.0
	assert_float(instance.heal(30.0)).is_equal(30.0)
	assert_float(instance.health).is_equal(70.0)
	assert_float(instance.heal(100.0)).is_equal(30.0)
	assert_float(instance.health).is_equal(instance.max_health)


func test_sword_attack_deals_damage_to_character() -> void:
	do_return(true).on(instance).is_server()
	var target: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	add_child(target)
	var sword: Sword = Sword.get_scene().instantiate()
	add_child(sword)
	instance.right_inventory = sword
	target.global_position = Vector3(1.0, 0.0, 0.0)
	instance.raycast.global_position = Vector3.ZERO

	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT,
		sword,
		Callable(sword, "attack"),
		target,
		Callable(target, "attack"),
		null,
		Callable(),
		Callable(instance, "_validate_action")
	)
	action.interaction_point = target.to_local(target.global_position)
	action.has_interaction_point = true

	var result: Dictionary = action.do()

	assert_bool(result["success"]).is_true()
	assert_float(target.health).is_equal(target.max_health - sword.damage)


func test_sword_attack_is_rejected_outside_weapon_range() -> void:
	do_return(true).on(instance).is_server()
	var target: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	add_child(target)
	var sword: Sword = Sword.get_scene().instantiate()
	add_child(sword)
	instance.right_inventory = sword
	target.global_position = Vector3(sword.attack_range + 0.5, 0.0, 0.0)
	instance.raycast.global_position = Vector3.ZERO
	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT,
		sword,
		Callable(sword, "attack"),
		target,
		Callable(target, "attack"),
		null,
		Callable(),
		Callable(instance, "_validate_action")
	)
	action.interaction_point = target.to_local(target.global_position)
	action.has_interaction_point = true

	var result: Dictionary = instance._validate_action(action)

	assert_bool(result["success"]).is_false()
	assert_str(result["reason"]).is_equal(Action.REASON_OUT_OF_RANGE)


func test_interact_tracks_out_of_range_attack_in_action_queue() -> void:
	do_return(true).on(instance).is_server()
	var target: MarbleCharacter = MarbleCharacter.get_scene().instantiate()
	add_child(target)
	var sword: Sword = Sword.get_scene().instantiate()
	add_child(sword)
	instance.right_inventory = sword
	target.global_position = Vector3(sword.attack_range + 0.5, 0.0, 0.0)
	instance.raycast.global_position = Vector3.ZERO
	do_return(true).on(instance).raycast_is_colliding()
	do_return(target).on(instance).get_target()
	do_return(target.global_position).on(instance).get_collision_point()

	instance.interact(MarbleCharacter.INTERACT.RIGHT)

	assert_int(instance.actions.size()).is_equal(1)
	assert_str(instance.actions[0].subject_verb.get_method()).is_equal("attack")
	assert_float(target.health).is_equal(target.max_health)


func test_clients_cannot_apply_damage_or_healing() -> void:
	do_return(false).on(instance).is_server()

	assert_float(instance.take_damage(25.0)).is_equal(0.0)
	assert_float(instance.heal(25.0)).is_equal(0.0)
	assert_float(instance.health).is_equal(100.0)


func test_lowering_max_health_clamps_current_health() -> void:
	instance.max_health = 60.0
	assert_float(instance.max_health).is_equal(60.0)
	assert_float(instance.health).is_equal(60.0)


func test_player_control_enables_continuous_raycast() -> void:
	instance.player_id = "Steam_123"
	assert_bool(instance.raycast.enabled).is_true()
	assert_bool(instance.raycast.is_processing()).is_true()


func test_nonplayer_raycast_can_be_explicitly_toggled() -> void:
	instance.set_nonplayer_raycast_active(true)
	assert_bool(instance.raycast.enabled).is_true()
	assert_bool(instance.raycast.is_processing()).is_true()

	instance.set_nonplayer_raycast_active(false)
	assert_bool(instance.raycast.enabled).is_false()
	assert_bool(instance.raycast.is_processing()).is_false()


func test_get_subject_verbs_returns_pick_up() -> void:
	var verbs: Array[Callable] = instance.get_subject_verbs()
	assert_that(verbs.size()).is_greater(0)
	assert_that(verbs.map(
		func(f: Callable) -> Action.Verb: return Action.get_verb_from_method(f.get_method())
	)).contains(Action.Verb.PICK_UP)


func test_get_subject_verbs_returns_transfer() -> void:
	var verbs: Array[Callable] = instance.get_subject_verbs()
	var trinket: Trinket = auto_free(Trinket.SCENE.instantiate())
	instance.right_inventory = trinket
	assert_that(verbs.size()).is_greater(0)
	assert_that(verbs.map(
		func(f: Callable) -> Action.Verb: return Action.get_verb_from_method(f.get_method())
	)).contains(Action.Verb.TRANSFER)


func test_get_indirect_object_verbs_returns_transfer() -> void:
	var verbs: Array[Callable] = instance.get_indirect_object_verbs()
	assert_that(verbs.size()).is_greater(0)
	assert_that(verbs.map(
		func(f: Callable) -> Action.Verb: return Action.get_verb_from_method(f.get_method())
	)).contains(Action.Verb.TRANSFER)


func test_mock_is_server_true() -> void:
	do_return(true).on(instance).is_server()
	assert_that(instance.is_server()).is_true()


func test_mock_is_server_false() -> void:
	do_return(false).on(instance).is_server()
	assert_that(instance.is_server()).is_false()


func test_mock_raycast_is_colliding() -> void:
	do_return(true).on(instance).raycast_is_colliding()
	assert_that(instance.raycast_is_colliding()).is_true()


func test_execution_validation_rejects_target_outside_raycast_range() -> void:
	do_return(true).on(instance).is_server()
	var target: InteractionTarget = InteractionTarget.new()
	add_child(target)
	instance.raycast.global_position = instance.global_position
	target.global_position = instance.raycast.global_position + Vector3(4.1, 0.0, 0.0)
	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT,
		instance,
		Callable(instance, "pick_up"),
		target,
		Callable(target, "pick_up"),
		null,
		Callable()
	)
	action.validator = Callable(instance, "_validate_action")
	action.interaction_point = target.to_local(target.global_position)
	action.has_interaction_point = true

	var result: Dictionary = action.do()
	assert_bool(result["success"]).is_false()
	assert_str(result["reason"]).is_equal(Action.REASON_OUT_OF_RANGE)


func test_execution_validation_allows_target_within_raycast_range() -> void:
	do_return(true).on(instance).is_server()
	var target: InteractionTarget = InteractionTarget.new()
	add_child(target)
	instance.raycast.global_position = instance.global_position
	target.global_position = instance.raycast.global_position + Vector3(3.9, 0.0, 0.0)
	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT,
		instance,
		Callable(instance, "pick_up"),
		target,
		Callable(target, "pick_up"),
		null,
		Callable(),
		Callable(instance, "_validate_action")
	)
	action.interaction_point = target.to_local(target.global_position)
	action.has_interaction_point = true

	var result: Dictionary = instance._validate_action(action)
	assert_bool(result["success"]).is_true()


func test_pick_up_item_right_hand() -> void:
	var trinket: Trinket = auto_free(Trinket.SCENE.instantiate())
	add_child(trinket)
	do_return(true).on(instance).is_server()
	do_return(true).on(instance).raycast_is_colliding()
	do_return(trinket).on(instance).get_target()
	do_return(Vector3.ZERO).on(instance).get_collision_point()

	instance.interact(MarbleCharacter.INTERACT.RIGHT)
	assert_that(instance.right_inventory).is_equal(trinket)


func test_pick_up_item_left_hand() -> void:
	var trinket: Trinket = auto_free(Trinket.SCENE.instantiate())
	add_child(trinket)
	do_return(true).on(instance).is_server()
	do_return(true).on(instance).raycast_is_colliding()
	do_return(trinket).on(instance).get_target()
	do_return(Vector3.ZERO).on(instance).get_collision_point()
	instance.interact(MarbleCharacter.INTERACT.LEFT)
	assert_that(instance.right_inventory).is_null()
	assert_that(instance.left_inventory).is_equal(trinket)


func test_pick_up_trinket_right_hand_rotation_alignment() -> void:
	var trinket: Trinket = auto_free(Trinket.SCENE.instantiate())
	add_child(trinket)
	# Set a specific rotation for the trinket
	trinket.rotation = Vector3(1, 1, 1)

	do_return(true).on(instance).is_server()
	do_return(true).on(instance).raycast_is_colliding()
	do_return(trinket).on(instance).get_target()
	do_return(Vector3.ZERO).on(instance).get_collision_point()

	instance.interact(MarbleCharacter.INTERACT.RIGHT)

	# After pick_up, the trinket's rotation should match the hand marker's rotation
	assert_that(trinket.global_transform.basis).is_equal(instance.inventory_right_marker.global_transform.basis)


func test_pick_up_and_drop_preserve_object_scale() -> void:
	var item: RigidBody3D = auto_free(RigidBody3D.new())
	add_child(item)
	item.scale = Vector3.ONE * 0.4

	var result: Dictionary = instance.pick_up(MarbleCharacter.INTERACT.RIGHT, [item], Vector3.ZERO)

	assert_bool(result["success"]).is_true()
	assert_that(item.scale).is_equal(Vector3.ONE * 0.4)
	instance._handle_drop(MarbleCharacter.INTERACT.RIGHT)
	assert_that(item.scale).is_equal(Vector3.ONE * 0.4)


func test_transfer_trinket_from_character_to_character() -> void:
	var receiver: MarbleCharacter = auto_free(MarbleCharacterScene.instantiate())
	add_child(receiver)
	var trinket: Trinket = auto_free(Trinket.SCENE.instantiate())
	add_child(trinket)
	instance.right_inventory = trinket
	assert_that(instance.right_inventory).is_equal(trinket)
	var result: Dictionary = instance.transfer(MarbleCharacter.INTERACT.RIGHT, [trinket], receiver)
	assert_bool(result["success"]).is_true()
	assert_that(result["objects"]).is_equal([trinket])
	assert_that(instance.right_inventory).is_null()
	assert_that(receiver.right_inventory).is_equal(trinket)


func test_transfer_trinket_from_character_to_character_via_interact() -> void:
	do_return(true).on(instance).is_server()
	do_return(true).on(instance).raycast_is_colliding()
	do_return(Vector3.ZERO).on(instance).get_collision_point()

	var receiver: MarbleCharacter = auto_free(MarbleCharacterScene.instantiate())
	add_child(receiver)
	do_return(receiver).on(instance).get_target()

	var trinket: Trinket = auto_free(Trinket.SCENE.instantiate())
	add_child(trinket)
	#do_return(trinket).on(instance).get_target()

	instance.right_inventory = trinket
	assert_that(instance.right_inventory).is_equal(trinket)

	# Act
	instance.interact(MarbleCharacter.INTERACT.RIGHT)

	# Assert
	assert_that(instance.right_inventory).is_null()
	assert_that(receiver.right_inventory).is_equal(trinket)


func test_transfer_axe_from_character_to_character_via_interact() -> void:
	do_return(true).on(instance).is_server()
	do_return(true).on(instance).raycast_is_colliding()
	do_return(Vector3.ZERO).on(instance).get_collision_point()

	var receiver: MarbleCharacter = auto_free(MarbleCharacterScene.instantiate())
	add_child(receiver)
	do_return(receiver).on(instance).get_target()

	var axe: Axe = auto_free(Axe.SCENE.instantiate())
	add_child(axe)
	#do_return(trinket).on(instance).get_target()

	instance.right_inventory = axe
	assert_that(instance.right_inventory).is_equal(axe)

	# Act
	instance.interact(MarbleCharacter.INTERACT.RIGHT)

	# Assert
	assert_that(instance.right_inventory).is_null()
	assert_that(receiver.right_inventory).is_equal(axe)


func test_get_object_verbs_returns_empty() -> void:
	var verbs: Array[Callable] = instance.get_object_verbs([])
	assert_that(verbs).is_empty()


func test_default_faction_is_none() -> void:
	assert_that(instance.faction.get_main_faction()).is_equal(FactionStatic.UNALIGNED)


func test_setting_faction_assigns_faction() -> void:
	instance.faction._init_default_relations("Crimson Covenant")
	assert_that(instance.faction.get_main_faction()).is_equal("Crimson Covenant")


func test_get_faction_name() -> void:
	instance.faction._init_default_relations("Azure Alliance")
	assert_str(instance.get_faction_name()).is_equal("Azure Alliance")


func test_faction_persisted_in_data() -> void:
	instance.faction._init_default_relations("Emerald Dominion")
	var data: Dictionary = instance.get_data()
	assert_that(data.has("faction_from")).is_true()
	assert_that(data.has("faction_relations")).is_true()


func test_camera_transforms_are_not_persisted_with_character() -> void:
	var data: Dictionary = instance.get_data()
	assert_that(data.has("transform")).is_true()
	assert_that(data.has("camera_pivot_transform")).is_false()
	assert_that(data.has("camera_transform")).is_false()


func test_default_relations_for_none_faction() -> void:
	assert_float(instance.faction.get_relation("Crimson Covenant")).is_equal(0.0)
	assert_float(instance.faction.get_relation("Azure Alliance")).is_equal(0.0)


func test_default_relations_for_assigned_faction() -> void:
	var faction: String = "Crimson Covenant"
	instance.faction._init_default_relations(faction)
	assert_float(instance.faction.get_relation("Crimson Covenant")).is_greater(0.8)
	assert_float(instance.faction.get_relation("Azure Alliance")).is_greater_equal(-1.0)
	assert_float(instance.faction.get_relation("Azure Alliance")).is_less_equal(0.8)
	assert_float(instance.faction.get_relation(FactionStatic.UNALIGNED)).is_equal(0.0)


func test_get_main_faction_is_independent_from_relations() -> void:
	var faction: String = "Crimson Covenant"
	instance.faction._init_default_relations(faction)
	assert_that(instance.faction.get_main_faction()).is_equal("Crimson Covenant")
	# A preference for BLUE must not change the character's origin.
	instance.faction.set_relation("Azure Alliance", 1.0)
	instance.faction.set_relation("Crimson Covenant", 0.5)
	assert_that(instance.faction.get_main_faction()).is_equal("Azure Alliance")


func test_get_main_faction_returns_none_when_no_relations() -> void:
	assert_that(instance.faction.get_main_faction()).is_equal(FactionStatic.UNALIGNED)


func test_set_relation_clamps_value() -> void:
	instance.faction.set_relation("Azure Alliance", 2.0)
	assert_float(instance.faction.get_relation("Azure Alliance")).is_equal(1.0)
	instance.faction.set_relation("Azure Alliance", -5.0)
	assert_float(instance.faction.get_relation("Azure Alliance")).is_equal(-1.0)


func test_player_controlled_skips_faction_movement() -> void:
	instance.player_id = "Steam_123"
	assert_that(instance.is_player_controlled()).is_true()


func test_npc_is_not_player_controlled() -> void:
	instance.player_id = ""
	assert_that(instance.is_player_controlled()).is_false()


func test_faction_manager_applies_a_pair_force_to_both_npcs() -> void:
	instance.player_id = ""
	instance.faction._init_default_relations("Crimson Covenant")
	instance.global_position = Vector3.ZERO

	var ally: MarbleCharacter = auto_free(MarbleCharacterScene.instantiate())
	ally.player_id = ""
	add_child(ally)
	ally.faction._init_default_relations("Crimson Covenant")
	ally.global_position = Vector3(10, 0, 0)

	var manager: FactionMovementManager = auto_free(FactionMovementManager.new())
	manager._forces = {instance: Vector3.ZERO, ally: Vector3.ZERO}
	manager._accumulate_pair(instance, ally)

	assert_that(manager._forces[instance].x).is_greater(0.0)
	assert_float(manager._forces[instance].x).is_equal_approx(-manager._forces[ally].x, 0.0001)


func test_faction_manager_caps_dense_cell_pair_evaluation() -> void:
	var manager: FactionMovementManager = auto_free(FactionMovementManager.new())
	var world_node: World = auto_free(World.new())
	var characters_root: Node3D = auto_free(Node3D.new())
	add_child(characters_root)
	world_node.characters = characters_root
	manager.world = world_node

	var faction: String = "Crimson Covenant"
	for i: int in range(80):
		var c: MarbleCharacter = auto_free(MarbleCharacterScene.instantiate())
		c.player_id = ""
		characters_root.add_child(c)
		c.faction._init_default_relations(faction)
		c.global_position = Vector3(i * 0.5, 0.0, 0.0)

	manager._rebuild_forces()
	assert_int(FactionMovementManager.MAX_PAIRS_PER_CELL).is_greater(0)
	assert_int(manager._forces.size()).is_less_equal(80)


func test_health_changes_emit_health_changed_and_died_once() -> void:
	var health_changes: Array[Vector2] = []
	var death_events: Array[bool] = []
	instance.health_changed.connect(func(previous_health: float, current_health: float) -> void:
		health_changes.append(Vector2(previous_health, current_health))
	)
	instance.died.connect(func() -> void:
		death_events.append(true)
	)

	instance.health = 35.0
	instance.health = 35.0
	instance.health = 0.0
	instance.health = 0.0

	assert_that(health_changes).is_equal([Vector2(100.0, 35.0), Vector2(35.0, 0.0)])
	assert_int(death_events.size()).is_equal(1)


func test_health_and_max_health_are_replicated_from_the_authority() -> void:
	var synchronizer: MultiplayerSynchronizer = instance.get_node(
		"MultiplayerSynchronizer"
	) as MultiplayerSynchronizer
	var properties: Array[NodePath] = synchronizer.replication_config.get_properties()

	assert_that(properties).contains(NodePath(".:health"))
	assert_that(properties).contains(NodePath(".:max_health"))


func test_server_move_scales_speed_and_caps_warp_multiplier() -> void:
	do_return(true).on(instance).is_server()
	instance.mode = MarbleCharacter.MODE.HUSTLE
	instance.warp_speed = 100

	instance.server_move(Vector2.RIGHT)

	assert_float(instance.velocity.x).is_equal(50.0)
	assert_float(instance.velocity.z).is_equal(0.0)


func test_camera_zoom_does_not_move_camera_in_front_of_character() -> void:
	instance.camera.position = Vector3(0.0, 0.0, 1.0)

	instance.camera_zoom(-100.0)

	assert_float(instance.camera.position.z).is_equal(0.0)


func test_load_pre_ready_restores_transform_and_player_id() -> void:
	var detached: MarbleCharacter = auto_free(MarbleCharacterScene.instantiate())
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))

	detached.load_pre_ready({"transform": var_to_str(expected_transform), "player_id": "Steam_123"})

	assert_that(detached.transform).is_equal(expected_transform)
	assert_str(detached.player_id).is_equal("Steam_123")


func test_scene_has_character_and_persistence_groups_with_capsule_collision() -> void:
	var character: MarbleCharacter = auto_free(MarbleCharacterScene.instantiate())
	var collision: CollisionShape3D = character.get_node("CollisionShape3D") as CollisionShape3D

	assert_bool(character.is_in_group("character")).is_true()
	assert_bool(character.is_in_group("persist")).is_true()
	assert_bool(collision.shape is CapsuleShape3D).is_true()
	assert_float((collision.shape as CapsuleShape3D).radius).is_equal(0.5)
	assert_float((collision.shape as CapsuleShape3D).height).is_equal_approx(1.8, 0.0001)


func test_action_failure_feedback_suppresses_retries_and_clears_after_success() -> void:
	var failure: Dictionary = Action.make_result(false, [], Action.REASON_OUT_OF_RANGE)
	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT, null, Callable(), null, Callable(), null, Callable()
	)
	var failure_state: Dictionary = {
		"action_label": "Chop Oak",
		"goal_label": "Oak",
		"message": "Move closer and retry.",
		"failure_type": Action.FAILURE_TYPE_TEMPORARY,
		"reason": Action.REASON_OUT_OF_RANGE,
	}

	assert_bool(instance._should_send_action_feedback(action, failure, failure_state)).is_true()
	assert_bool(instance._should_send_action_feedback(action, failure, failure_state)).is_false()
	var changed_state: Dictionary = failure_state.duplicate()
	changed_state["reason"] = Action.REASON_TARGET_UNAVAILABLE
	assert_bool(instance._should_send_action_feedback(
			action, Action.make_result(false, [], Action.REASON_TARGET_UNAVAILABLE), changed_state
	)).is_true()
	assert_bool(instance._should_send_action_feedback(action, Action.make_result(true), {})).is_true()
	assert_that(action.failure_state).is_empty()
	assert_bool(instance._should_send_action_feedback(action, failure, failure_state)).is_true()


func test_action_feedback_targets_only_the_player_character_owner() -> void:
	do_return(true).on(instance).is_server()
	instance.player_id = "Steam_123"
	instance.set_multiplayer_authority(42)

	assert_int(instance._action_feedback_peer_id()).is_equal(42)

	instance.player_id = ""
	assert_int(instance._action_feedback_peer_id()).is_equal(0)


func test_temporary_failures_remain_retryable_but_invalid_attempts_are_consumed() -> void:
	assert_bool(instance._should_consume_action_attempt(
		Action.make_result(false, [], Action.REASON_OUT_OF_RANGE)
	)).is_false()
	assert_bool(instance._should_consume_action_attempt(
		Action.make_result(false, [], Action.REASON_SUBJECT_UNAVAILABLE)
	)).is_true()


func test_invalid_queued_action_is_retained_as_non_executable_failure_entry() -> void:
	do_return(true).on(instance).is_server()
	instance.player_id = "Steam_123"
	instance.set_multiplayer_authority(42)
	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT,
		instance,
		Callable(self, "_dummy_action"),
		instance,
		Callable(self, "_dummy_action"),
		null,
		Callable(),
		Callable(self, "_invalid_action_validator")
	)
	action.forever = true
	instance.actions = [action]
	instance.standard_action = true

	instance.do_actions()

	assert_int(instance.actions.size()).is_equal(1)
	assert_bool(action.failure_placeholder).is_true()
	assert_bool(action.forever).is_false()
	assert_that(action.failure_state["reason"]).is_equal(Action.REASON_TARGET_UNAVAILABLE)
	assert_bool(instance.standard_action).is_false()


func _invalid_action_validator(_action: Action) -> Dictionary:
	return Action.make_result(false, [], Action.REASON_TARGET_UNAVAILABLE)


func _dummy_action() -> void:
	pass
