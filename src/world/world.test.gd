# GdUnit generated TestSuite
#class_name WorldTest
extends GdUnitTestSuite
@warning_ignore('unused_parameter')
@warning_ignore('return_value_discarded')

# TestSuite generated from
const __source: String = 'res://src/world/world.gd'

var _game: Node


func after_test() -> void:
	if is_instance_valid(_game):
		get_tree().root.remove_child(_game)
		_game.free()


func test_get_ground_y() -> void:
	# Verify get_ground_y returns the floor collision height
	var world_scene: PackedScene = preload("res://src/world/world.tscn")
	_game = Node.new()
	_game.name = "Game"
	get_tree().root.add_child(_game)
	var world: World = world_scene.instantiate()
	world.name = "World"
	_game.add_child(world)
	# Need to wait a physics frame for the space state to be available
	await get_tree().physics_frame
	var y: float = world.get_ground_y(0.0, 0.0)
	# The world scene has a floor collision shape at y=-6
	assert_float(y).is_equal_approx(23.139923,.00001)
