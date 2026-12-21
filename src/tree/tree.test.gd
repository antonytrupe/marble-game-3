class_name MarbleTreeTest
extends GdUnitTestSuite


func test_chop_progress_scales_with_tree_size() -> void:
	var tree: MarbleTree = auto_free(MarbleTree.new())
	var meshes: Array[MeshInstance3D] = []
	for _i: int in range(11):
		meshes.append(auto_free(MeshInstance3D.new()))
	tree.meshes = meshes
	tree.scale = Vector3.ONE * 0.5

	tree.chop(MarbleCharacter.INTERACT.RIGHT, [])
	tree.chop(MarbleCharacter.INTERACT.RIGHT, [])

	assert_float(tree.chop_progress).is_equal_approx(2.0 / 20.5, 0.0001)
	assert_int(tree.chop_stage).is_equal(1)


func test_chop_progress_is_available_only_as_an_object_verb() -> void:
	var tree: MarbleTree = auto_free(MarbleTree.new())
	assert_int(tree.get_object_verbs(["chop"]).size()).is_equal(1)
	assert_that(tree.get_object_verbs(["pick_up"])).is_empty()
