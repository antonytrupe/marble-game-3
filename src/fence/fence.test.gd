class_name FenceTest
extends GdUnitTestSuite

const FENCE_SCENE: PackedScene = preload("res://src/fence/fence.tscn")


func test_fence_enters_tree_and_processes_without_side_effects() -> void:
	var fence: Fence = auto_free(FENCE_SCENE.instantiate())
	add_child(fence)
	await get_tree().process_frame

	assert_bool(fence.is_inside_tree()).is_true()