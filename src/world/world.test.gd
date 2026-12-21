# GdUnit generated TestSuite
#class_name WorldTest
extends GdUnitTestSuite
@warning_ignore('unused_parameter')
@warning_ignore('return_value_discarded')

# TestSuite generated from
const __source: String = 'res://src/world/world.gd'

var _game: Node


class StubWorld extends World:
	func get_ground_y(_x: float, _z: float) -> float:
		return 4.5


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


func test_underworld_raiser_sets_each_node_to_ground_height() -> void:
	var world: StubWorld = auto_free(StubWorld.new())
	var first_node: Node3D = auto_free(Node3D.new())
	var second_node: Node3D = auto_free(Node3D.new())
	first_node.position = Vector3(1.0, -10.0, 2.0)
	second_node.position = Vector3(-3.0, 20.0, 7.0)

	world.underworld_raiser([first_node, second_node])

	assert_float(first_node.position.y).is_equal(4.5)
	assert_float(second_node.position.y).is_equal(4.5)
