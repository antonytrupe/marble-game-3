# GdUnit generated TestSuite
class_name SpringTest
extends GdUnitTestSuite
@warning_ignore('unused_parameter')
@warning_ignore('return_value_discarded')

# TestSuite generated from
const __source: String = 'res://src/spring/spring.gd'


func test_find_lowest_neighbor() -> void:
	var spring: Spring = _create_spring_with_test_world()
	await get_tree().physics_frame

	var origin: Vector3 = Vector3(0.0, 5.0, 0.0)
	var result: Dictionary = spring.find_lowest_neighbor(origin)

	assert_that(result.position).is_equal(origin)
	assert_that(result.normal).is_equal(Vector3.UP)


func _create_spring_with_test_world() -> Spring:
	var game_root: Node = auto_free(Node.new())
	game_root.name = "Game"
	get_tree().root.add_child(game_root)
	var world: World = mock(World)
	world.name = "World"
	for child_name: String in ["Characters", "Flora", "Fauna", "Terra", "WarpMonuments", "Items"]:
		var child: Node3D = Node3D.new()
		child.name = child_name
		world.add_child(child)
		child.owner = world
		if child_name != "Items":
			child.unique_name_in_owner = true
	game_root.add_child(world)
	var spring: Spring = Spring.SCENE.instantiate()
	add_child(spring)
	return spring
