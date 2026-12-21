class_name TreeSpawnTest
extends GdUnitTestSuite

var _server: Server
var _mock_world: World
var _mock_flora: Node


func before_test() -> void:
	_server = auto_free(Server.new())
	_mock_world = auto_free(mock(World))
	_mock_flora = auto_free(Node.new())
	_server.world = _mock_world
	_mock_world.flora = _mock_flora
	do_return(0.0).on(_mock_world).get_ground_y(any_float(), any_float())


func _free_flora_children() -> void:
	for child: Node in _mock_flora.get_children():
		child.free()


func test_spawn_trees_avoids_overlap() -> void:
	var existing_tree: MarbleTree = MarbleTree.new()
	existing_tree.position = Vector3(0, 0, 0)
	existing_tree.scale = Vector3(1, 1, 1)
	_server.world.flora.add_child(existing_tree)
	_server._spawn_trees(10, Vector3(0, 0, 0))

	var trees: Array[Node] = _mock_flora.get_children()
	assert_int(trees.size()).is_equal(11)

	for i: int in range(trees.size()):
		for j: int in range(i + 1, trees.size()):
			var first_tree: Node3D = trees[i]
			var second_tree: Node3D = trees[j]
			assert_float(first_tree.position.distance_to(second_tree.position)).is_greater_equal(4.9)
	_free_flora_children()


func test_spawn_single_tree_in_front_of_character() -> void:
	var character: MarbleCharacter = auto_free(MarbleCharacter.new())
	character.position = Vector3(10, 0, 10)
	# Looking towards -Z (default)
	character.transform.basis = Basis.IDENTITY

	# Act
	_server._spawn_trees(1, character.position, 0.0, character)

	# Assert
	var spawned_tree: MarbleTree = _mock_flora.get_child(0)
	assert_int(_mock_flora.get_child_count()).is_equal(1)

	# Expected position: center (10,0,10) + forward (0,0,-1) * 4.0 = (10, 0, 6)
	assert_float(spawned_tree.position.x).is_equal(10.0)
	assert_float(spawned_tree.position.z).is_equal(6.0)
	_free_flora_children()
