class_name FactionMovementTest
extends GdUnitTestSuite


func create_character(faction_relation: float, position: Vector3, parent: Node = null, authority: bool = true) -> MarbleCharacter:
	var character: MarbleCharacter = mock("res://src/character/character.tscn", CALL_REAL_FUNC)
	if parent:
		parent.add_child(character)
	else:
		add_child(character)
	character.faction._init_default_relations("Crimson Covenant")
	character.faction.set_relation("Crimson Covenant", faction_relation)
	var local_peer_id: int = character.multiplayer.get_unique_id()
	character.set_multiplayer_authority(local_peer_id if authority else local_peer_id + 1)
	character.global_position = position
	return character


func test_friendly_characters_attract_each_other() -> void:
	var character: MarbleCharacter = create_character(1.0, Vector3.ZERO)
	var other: MarbleCharacter = create_character(1.0, Vector3(10.0, 0.0, 0.0))

	var force: Vector3 = FactionMovement.calculate_pair_force(character, other)
	assert_float(force.x).is_equal_approx(3.2, 0.0001)
	assert_float(force.z).is_equal(0.0)


func test_hostile_characters_repel_within_repel_range() -> void:
	var character: MarbleCharacter = create_character(1.0, Vector3.ZERO)
	var other: MarbleCharacter = create_character(-1.0, Vector3(10.0, 0.0, 0.0))

	var force: Vector3 = FactionMovement.calculate_pair_force(character, other)
	assert_float(force.x).is_equal_approx(-0.8, 0.0001)


func test_hostile_characters_do_not_repel_beyond_repel_range() -> void:
	var character: MarbleCharacter = create_character(1.0, Vector3.ZERO)
	var distance: float = FactionRelation.REPEL_RANGE + 1.0
	var other: MarbleCharacter = create_character(-1.0, Vector3(distance, 0.0, 0.0))

	assert_that(FactionMovement.calculate_pair_force(character, other)).is_equal(Vector3.ZERO)


func test_separation_force_overrides_faction_relation() -> void:
	var character: MarbleCharacter = create_character(1.0, Vector3.ZERO)
	var other: MarbleCharacter = create_character(1.0, Vector3(4.0, 0.0, 0.0))

	var force: Vector3 = FactionMovement.calculate_pair_force(character, other)
	assert_float(force.x).is_equal(-1.0)


func test_pair_force_is_zero_for_coincident_or_out_of_range_characters() -> void:
	var character: MarbleCharacter = create_character(1.0, Vector3.ZERO)
	var coincident: MarbleCharacter = create_character(1.0, Vector3.ZERO)
	var distant: MarbleCharacter = create_character(1.0, Vector3(257.0, 0.0, 0.0))

	assert_that(FactionMovement.calculate_pair_force(character, coincident)).is_equal(Vector3.ZERO)
	assert_that(FactionMovement.calculate_pair_force(character, distant)).is_equal(Vector3.ZERO)


func test_zero_force_brakes_horizontal_velocity_but_preserves_vertical_velocity() -> void:
	var character: MarbleCharacter = create_character(1.0, Vector3.ZERO)
	character.velocity = Vector3(4.0, 3.0, -2.0)
	FactionMovement.apply_force(character, Vector3.ZERO, 0.5)

	assert_that(character.velocity).is_equal(Vector3(2.0, 3.0, -1.0))


func assert_manager_excludes(character: MarbleCharacter) -> void:
	var world: World = auto_free(World.new())
	world.characters = character.get_parent() as Node3D
	var manager: FactionMovementManager = auto_free(FactionMovementManager.new())
	manager.world = world
	manager._rebuild_forces()

	assert_bool(manager._forces.has(character)).is_false()


func test_manager_ignores_non_authoritative_characters() -> void:
	var characters: Node3D = auto_free(Node3D.new())
	add_child(characters)
	assert_manager_excludes(create_character(1.0, Vector3.ZERO, characters, false))


func test_manager_ignores_player_controlled_characters() -> void:
	var characters: Node3D = auto_free(Node3D.new())
	add_child(characters)
	var character: MarbleCharacter = create_character(1.0, Vector3.ZERO, characters)
	character.player_id = "Steam_123"
	assert_manager_excludes(character)


func test_manager_ignores_unaligned_characters() -> void:
	var characters: Node3D = auto_free(Node3D.new())
	add_child(characters)
	var character: MarbleCharacter = create_character(1.0, Vector3.ZERO, characters)
	character.faction = auto_free(Faction.new())
	assert_manager_excludes(character)


func test_manager_uses_floor_for_negative_grid_positions() -> void:
	var manager: FactionMovementManager = auto_free(FactionMovementManager.new())
	assert_that(manager._cell_for(Vector3(-0.1, 0.0, -256.0))).is_equal(Vector2i(-1, -1))


func test_manager_rebuilds_forces_for_characters_in_adjacent_cells() -> void:
	var characters: Node3D = auto_free(Node3D.new())
	add_child(characters)
	var world: World = auto_free(World.new())
	world.characters = characters
	var manager: FactionMovementManager = auto_free(FactionMovementManager.new())
	manager.world = world
	var first: MarbleCharacter = create_character(1.0, Vector3(250.0, 0.0, 0.0), characters)
	var second: MarbleCharacter = create_character(1.0, Vector3(260.0, 0.0, 0.0), characters)

	manager._rebuild_forces()

	assert_bool(manager._forces.has(first)).is_true()
	assert_bool(manager._forces.has(second)).is_true()
	assert_float(manager._forces[first].x).is_equal_approx(3.2, 0.0001)
	assert_float(manager._forces[second].x).is_equal_approx(-3.2, 0.0001)