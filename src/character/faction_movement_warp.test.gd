# GdUnit generated TestSuite
class_name FactionMovementWarpTest
extends GdUnitTestSuite

var instance: MarbleCharacter
var characters: Node3D
var manager: FactionMovementManager

func before_test() -> void:
	instance = mock("res://src/character/character.tscn", CALL_REAL_FUNC)
	instance.player_id = ""
	do_return(true).on(instance).is_multiplayer_authority()
	characters = auto_free(Node3D.new())
	add_child(characters)
	characters.add_child(instance)
	var world: World = auto_free(World.new())
	world.characters = characters
	manager = auto_free(FactionMovementManager.new())
	manager.world = world

func after_test() -> void:
	pass

func test_warp_speed_affects_velocity() -> void:
	var other: MarbleCharacter = mock("res://src/character/character.tscn", CALL_REAL_FUNC)
	characters.add_child(other)
	other.player_id = ""
	do_return(true).on(other).is_multiplayer_authority()

	instance.faction._init_default_relations("Crimson Covenant")
	other.faction._init_default_relations("Crimson Covenant")
	other.global_position = Vector3(10, 0, 0)

	# Test with warp_speed = 1
	instance.warp_speed = 1
	instance.velocity = Vector3.ZERO
	manager._physics_process(0.1)
	var velocity_warp_1:float = instance.velocity.x
	# Check that it actually moved
	assert_bool(velocity_warp_1 > 0.001).is_true()

	# Test with warp_speed = 2
	instance.warp_speed = 2
	instance.velocity = Vector3.ZERO
	manager._physics_process(0.1)
	var velocity_warp_2:float  = instance.velocity.x

	# We WANT it to be different (higher)
	assert_bool(velocity_warp_2 >= velocity_warp_1 * 1.5).is_true()
