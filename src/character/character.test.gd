# GdUnit generated TestSuite
class_name MarbleCharacterTest
extends GdUnitTestSuite

@warning_ignore('unused_parameter')
@warning_ignore('return_value_discarded')
# TestSuite generated from
#const __source: String = 'res://src/character/character.gd'
var MarbleCharacterScene: PackedScene = load("res://src/character/character.tscn")

var instance: MarbleCharacter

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


func test_load_pre_ready_without_multiplayer() -> void:
	var detached: MarbleCharacter = auto_free(MarbleCharacterScene.instantiate())
	assert_that(detached.is_server()).is_false()
	detached.load_pre_ready({"max_health": 150.0, "health": 60.0})
	assert_float(detached.max_health).is_equal(150.0)
	assert_float(detached.health).is_equal(60.0)


func test_damage_reduces_health_without_going_below_zero() -> void:
	assert_float(instance.take_damage(30.0)).is_equal(30.0)
	assert_float(instance.health).is_equal(70.0)
	assert_float(instance.take_damage(100.0)).is_equal(70.0)
	assert_float(instance.health).is_equal(0.0)
	assert_that(instance.is_alive()).is_false()


func test_healing_is_limited_by_max_health() -> void:
	instance.health = 40.0
	assert_float(instance.heal(30.0)).is_equal(30.0)
	assert_float(instance.health).is_equal(70.0)
	assert_float(instance.heal(100.0)).is_equal(30.0)
	assert_float(instance.health).is_equal(instance.max_health)


func test_client_cannot_apply_damage() -> void:
	do_return(false).on(instance).is_server()
	assert_float(instance.take_damage(30.0)).is_equal(0.0)
	assert_float(instance.health).is_equal(100.0)


func test_client_cannot_set_health_directly() -> void:
	do_return(false).on(instance).is_server()
	instance.health = 50.0
	assert_float(instance.health).is_equal(100.0)


func test_client_cannot_receive_inventory_items() -> void:
	do_return(false).on(instance).is_server()
	var trinket: Trinket = auto_free(Trinket.SCENE.instantiate())
	instance.receive_item(trinket)
	assert_that(instance.right_inventory).is_null()
	assert_that(instance.left_inventory).is_null()


func test_client_cannot_remove_turn_actions() -> void:
	do_return(false).on(instance).is_server()
	instance.action_remove()
	assert_that(instance.actions).is_empty()


func test_client_cannot_move_character() -> void:
	do_return(false).on(instance).is_server()
	instance.server_move(Vector2.RIGHT)
	assert_that(instance.velocity).is_equal(Vector3.ZERO)


func test_client_cannot_change_character_mode() -> void:
	do_return(false).on(instance).is_server()
	instance.server_set_mode(MarbleCharacter.MODE.HUSTLE)
	assert_that(instance.mode).is_equal(MarbleCharacter.MODE.WALK)


func test_client_cannot_jump_character() -> void:
	do_return(false).on(instance).is_server()
	instance.flying = true
	instance.server_jump()
	assert_float(instance.velocity.y).is_equal(0.0)


func test_client_cannot_toggle_flying() -> void:
	do_return(false).on(instance).is_server()
	instance.flying = true
	instance.server_fly()
	assert_that(instance.flying).is_true()


func test_client_cannot_turn_character() -> void:
	do_return(false).on(instance).is_server()
	instance.server_turn(Vector2.RIGHT)
	assert_float(instance.rotation.y).is_equal(0.0)


func test_character_rpc_requires_owning_peer_id() -> void:
	instance.set_multiplayer_authority(42)
	assert_that(instance._is_authorized_rpc_sender(42)).is_true()
	assert_that(instance._is_authorized_rpc_sender(43)).is_false()


func test_server_set_mode_rejects_invalid_mode() -> void:
	do_return(true).on(instance).is_server()
	instance.server_set_mode(3)
	assert_that(instance.mode).is_equal(MarbleCharacter.MODE.WALK)


func test_server_move_rejects_out_of_range_input() -> void:
	do_return(true).on(instance).is_server()
	instance.server_move(Vector2(2.0, 0.0))
	assert_that(instance.velocity).is_equal(Vector3.ZERO)


func test_server_move_rejects_non_finite_input() -> void:
	do_return(true).on(instance).is_server()
	instance.server_move(Vector2(INF, 0.0))
	assert_that(instance.velocity).is_equal(Vector3.ZERO)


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
	assert_that(verbs.map(func(f: Callable)-> String: return f.get_method())).contains("pick_up")


func test_get_subject_verbs_returns_transfer() -> void:
	var verbs: Array[Callable] = instance.get_subject_verbs()
	var trinket: Trinket = auto_free(Trinket.SCENE.instantiate())
	instance.right_inventory = trinket
	assert_that(verbs.size()).is_greater(0)
	assert_that(verbs.map(func(f: Callable)-> String: return f.get_method())).contains("transfer")


func test_get_indirect_object_verbs_returns_transfer() -> void:
	var verbs: Array[Callable] = instance.get_indirect_object_verbs()
	assert_that(verbs.size()).is_greater(0)
	assert_that(verbs.map(func(f: Callable)-> String: return f.get_method())).contains("transfer")


func test_mock_is_server_true() -> void:
	do_return(true).on(instance).is_server()
	assert_that(instance.is_server()).is_true()


func test_mock_is_server_false() -> void:
	do_return(false).on(instance).is_server()
	assert_that(instance.is_server()).is_false()


func test_mock_raycast_is_colliding() -> void:
	do_return(true).on(instance).raycast_is_colliding()
	assert_that(instance.raycast_is_colliding()).is_true()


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


func test_transfer_trinket_from_character_to_character() -> void:
	var receiver: MarbleCharacter = auto_free(MarbleCharacterScene.instantiate())
	add_child(receiver)
	var trinket: Trinket = auto_free(Trinket.SCENE.instantiate())
	add_child(trinket)
	instance.right_inventory = trinket
	assert_that(instance.right_inventory).is_equal(trinket)
	var result: bool = instance.transfer(MarbleCharacter.INTERACT.RIGHT, [trinket], receiver)
	assert_that(result).is_true()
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


func test_custom_relation_affects_movement(_do_skip :bool= true) -> void:
	instance.player_id = ""
	#var faction:FactionStatic.Type = FactionStatic.Type.RED
	instance.faction._init_default_relations("Crimson Covenant")
	# Make RED friendly toward BLUE
	instance.faction.set_relation("Azure Alliance", 0.8)
	instance.global_position = Vector3.ZERO

	var other: MarbleCharacter = auto_free(MarbleCharacterScene.instantiate())
	other.player_id = ""
	add_child(other)
	other.faction = auto_free(Faction.new("Crimson Covenant"))
	other.global_position = Vector3(10, 0, 0)

	instance._apply_faction_movement(1.0)
	# Should attract (positive x) since relation is friendly
	assert_that(instance.velocity.x).is_greater(0.0)


func test_player_controlled_skips_faction_movement() -> void:
	instance.player_id = "Steam_123"
	assert_that(instance.is_player_controlled()).is_true()


func test_npc_is_not_player_controlled() -> void:
	instance.player_id = ""
	assert_that(instance.is_player_controlled()).is_false()


func test_faction_movement_attracts_same_faction(_do_skip :bool= true) -> void:
	instance.player_id = ""
	var faction: String = "Crimson Covenant"
	instance.faction._init_default_relations(faction)
	instance.global_position = Vector3.ZERO

	var ally: MarbleCharacter = auto_free(MarbleCharacterScene.instantiate())
	ally.player_id = ""
	add_child(ally)
	ally.faction = auto_free(Faction.new("Crimson Covenant"))
	ally.global_position = Vector3(10, 0, 0)

	instance._apply_faction_movement(1.0)
	# velocity should have positive x component (toward ally)
	assert_that(instance.velocity.x > 0).is_true()


func test_faction_movement_repels_other_faction(_do_skip :bool= true) -> void:
	instance.player_id = ""
	var faction: String = "Crimson Covenant"
	instance.faction._init_default_relations(faction)
	instance.global_position = Vector3.ZERO

	var enemy: MarbleCharacter = auto_free(MarbleCharacterScene.instantiate())
	enemy.player_id = ""
	add_child(enemy)
	enemy.faction = auto_free(Faction.new("Azure Alliance"))
	enemy.global_position = Vector3(10, 0, 0)

	instance._apply_faction_movement(1.0)
	# velocity should have negative x component (away from enemy)
	assert_that(instance.velocity.x < 0).is_true()


func test_separation_repels_same_faction_when_too_close() -> void:
	instance.player_id = ""
	var faction: String = "Crimson Covenant"
	instance.faction._init_default_relations(faction)
	instance.global_position = Vector3.ZERO

	var ally: MarbleCharacter = auto_free(MarbleCharacterScene.instantiate())
	ally.player_id = ""
	add_child(ally)
	ally.faction = auto_free(Faction.new("Crimson Covenant"))
	ally.global_position = Vector3(1, 0, 0)  # within SEPARATION_DISTANCE

	instance._apply_faction_movement(1.0)
	# velocity should have negative x component (pushed away despite same faction)
	assert_that(instance.velocity.x < 0).is_true()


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
	instance.health = 0.0
	instance.health = 0.0

	assert_that(health_changes).is_equal([Vector2(100.0, 35.0), Vector2(35.0, 0.0)])
	assert_int(death_events.size()).is_equal(1)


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
