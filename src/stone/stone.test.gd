class_name StoneTest
extends GdUnitTestSuite

var _game: Node
var _world: World


func before_test() -> void:
	_game = Node.new()
	_game.name = "Game"
	_world = mock(World)
	_world.name = "World"
	for child_name: String in ["Characters", "Flora", "Fauna", "Terra", "WarpMonuments", "Items"]:
		var child: Node3D = Node3D.new()
		child.name = child_name
		_world.add_child(child)
		child.owner = _world
		if child_name != "Items":
			child.unique_name_in_owner = true
	_game.add_child(_world)
	get_tree().root.add_child(_game)


func after_test() -> void:
	if is_instance_valid(_game):
		get_tree().root.remove_child(_game)
		_game.free()


class CraftingCharacter extends MarbleCharacter:
	var inventory: Dictionary = {}
	var skill_ups: Array[Array] = []

	func skillup(skill: String, amount: int) -> void:
		skill_ups.append([skill, amount])


class WoodTool extends Node:
	var category: String = "Wood"


func test_load_post_ready_restores_saved_stone_properties() -> void:
	var stone: Stone = auto_free(Stone.new())
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(3.0, 4.0, 5.0))
	stone.load_post_ready({
		"transform": var_to_str(expected_transform),
		"age": 123.5,
		"warp_speed": 4,
		"hardness": 80.0,
		"sharpness": 0.75,
		"brittleness": 35.0
	})

	assert_that(stone.transform).is_equal(expected_transform)
	assert_float(stone.age).is_equal(123.5)
	assert_int(stone.warp_speed).is_equal(4)
	assert_float(stone.hardness).is_equal(80.0)
	assert_float(stone.sharpness).is_equal(0.75)
	assert_float(stone.brittleness).is_equal(35.0)


func test_load_pre_ready_restores_saved_transform() -> void:
	var stone: Stone = auto_free(Stone.new())
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(6.0, 7.0, 8.0))

	stone.load_pre_ready({"transform": var_to_str(expected_transform)})

	assert_that(stone.transform).is_equal(expected_transform)


func test_save_node_includes_crafting_properties() -> void:
	var stone: Stone = auto_free(Stone.new())
	stone.age = 100.0
	stone.warp_speed = 3
	stone.hardness = 75.0
	stone.sharpness = 0.25
	stone.brittleness = 60.0

	var data: Dictionary = stone.save_node()
	assert_float(data.age).is_equal(100.0)
	assert_int(data.warp_speed).is_equal(3)
	assert_float(data.hardness).is_equal(75.0)
	assert_float(data.sharpness).is_equal(0.25)
	assert_float(data.brittleness).is_equal(60.0)
	assert_str(stone.get_data().parent).is_empty()


func test_process_advances_age_by_warp_speed() -> void:
	var stone: Stone = auto_free(Stone.new())
	stone.age = 10.0
	stone.warp_speed = 4

	stone._process(0.5)

	assert_float(stone.age).is_equal(12.0)


func test_get_actions_depends_on_parent_context() -> void:
	var terra: Node3D = auto_free(Node3D.new())
	terra.name = "Terra"
	var ground_stone: Stone = Stone.new()
	terra.add_child(ground_stone)
	assert_that(ground_stone.get_actions()).is_equal(["pick_up"])


func test_scene_has_persistence_group_and_sphere_collision() -> void:
	var stone_scene: PackedScene = load("res://src/stone/stone.tscn") as PackedScene
	var stone: Stone = auto_free(stone_scene.instantiate())
	var collision: CollisionShape3D = stone.get_node("CollisionShape3D") as CollisionShape3D

	assert_bool(stone.is_in_group("persist")).is_true()
	assert_bool(collision.shape is SphereShape3D).is_true()
	assert_float((collision.shape as SphereShape3D).radius).is_equal_approx(0.1, 0.0001)


func test_ready_initializes_hardness_and_brittleness_in_range() -> void:
	var stone: Stone = Stone.new()
	_world.terra.add_child(stone)

	assert_float(stone.hardness).is_between(1.0, 100.0)
	assert_float(stone.brittleness).is_between(1.0, 100.0)


func test_craft_improves_weaker_stone_tool_and_preserves_other_tools() -> void:
	var stone: Stone = auto_free(Stone.new())
	stone.hardness = 80.0
	var sharper_tool: Stone = auto_free(Stone.new())
	sharper_tool.name = "SharperTool"
	sharper_tool.hardness = 40.0
	sharper_tool.brittleness = 50.0
	sharper_tool.sharpness = 0.2
	var harder_tool: Stone = auto_free(Stone.new())
	harder_tool.name = "HarderTool"
	harder_tool.hardness = 90.0
	var equal_tool: Stone = auto_free(Stone.new())
	equal_tool.name = "EqualTool"
	equal_tool.hardness = 80.0
	var wood_tool: WoodTool = auto_free(WoodTool.new())
	wood_tool.name = "WoodTool"
	var player: CraftingCharacter = auto_free(CraftingCharacter.new())
	player.inventory = {
		"sharper": sharper_tool,
		"harder": harder_tool,
		"equal": equal_tool,
		"wood": wood_tool,
	}

	var result: Dictionary = stone.craft(player, {
		"sharper": true,
		"harder": true,
		"equal": true,
		"wood": true,
	})

	assert_float(sharper_tool.sharpness).is_equal_approx(0.6, 0.0001)
	assert_that(player.skill_ups).is_equal([["knapping", 1]])
	assert_bool(result.has("SharperTool")).is_true()
	assert_bool(result.has("HarderTool")).is_true()
	assert_bool(result.has("EqualTool")).is_true()
	assert_bool(result.has("WoodTool")).is_true()
	assert_object(result.HarderTool).is_same(harder_tool)


func test_pick_up_returns_saved_stone_without_transform_and_queues_free() -> void:
	var terra: Node3D = Node3D.new()
	terra.name = "Terra"
	add_child(terra)
	var stone: Stone = Stone.new()
	stone.name = "PickedStone"
	terra.add_child(stone)
	stone.hardness = 70.0

	var result: Dictionary = stone.pick_up()

	assert_bool(stone.is_queued_for_deletion()).is_true()
	assert_bool(result.PickedStone.has("transform")).is_false()
	assert_float(result.PickedStone.hardness).is_equal(70.0)


func test_get_actions_returns_knap_for_character_parent() -> void:
	var character: MarbleCharacter = auto_free(MarbleCharacter.new())
	var stone: Stone = Stone.new()
	character.add_child(stone)

	assert_that(stone.get_actions()).is_equal(["knap"])


func test_get_actions_returns_empty_for_unrecognized_parent() -> void:
	var parent: Node = Node.new()
	add_child(parent)
	var stone: Stone = Stone.new()
	parent.add_child(stone)

	assert_that(stone.get_actions()).is_empty()


func test_data_methods_include_parent_and_handle_missing_transform() -> void:
	var parent: Node = Node.new()
	parent.name = "StoneParent"
	add_child(parent)
	var stone: Stone = Stone.new()
	stone.name = "NestedStone"
	parent.add_child(stone)
	stone.age = 200.0
	stone.load_pre_ready({})
	stone.load_post_ready({"unknown_field": 1})

	var data: Dictionary = stone.get_data()

	assert_str(data.parent).is_equal(str(parent.get_path()))
	assert_str(data.category).is_equal("Stone")
	assert_that(stone.toDictionary()).is_equal(stone.save_node())
	assert_float(stone.age).is_equal(200.0)