class_name EntityRegistryTest
extends GdUnitTestSuite


func test_definitions_have_unique_ids_and_chat_names() -> void:
	var ids: Dictionary = {}
	var chat_names: Dictionary = {}
	var definitions: Array[EntityDef] = EntityRegistry.get_definitions()
	assert_int(definitions.size()).is_equal(18)
	for definition: EntityDef in definitions:
		assert_bool(ids.has(definition.id)).is_false()
		ids[definition.id] = true
		assert_object(definition.scene).is_not_null()
		assert_str(definition.scene.resource_path).is_not_empty()
		for chat_name: StringName in definition.chat_names:
			assert_bool(chat_names.has(chat_name)).is_false()
			chat_names[chat_name] = true


func test_persisted_world_scenes_are_registered() -> void:
	var registered_scenes: Dictionary = {}
	for definition: EntityDef in EntityRegistry.get_definitions():
		registered_scenes[definition.scene.resource_path] = true

	var persisted_world_scenes: Array[String] = [
		"res://src/acorn/acorn.tscn",
		"res://src/apple/apple_3d.tscn",
		"res://src/axe/axe.tscn",
		"res://src/board/board.tscn",
		"res://src/bush/bush.tscn",
		"res://src/cant/cant.tscn",
		"res://src/character/character.tscn",
		"res://src/fence/fence.tscn",
		"res://src/log/log.tscn",
		"res://src/monster/monster.tscn",
		"res://src/warp_monument/warp_monument.tscn",
		"res://src/saw/saw.tscn",
		"res://src/spring/spring.tscn",
		"res://src/stick/stick.tscn",
		"res://src/stone/stone.tscn",
		"res://src/stump/stump.tscn",
		"res://src/tree/tree.tscn",
		"res://src/trinket/trinket.tscn",
	]
	for scene_path: String in persisted_world_scenes:
		assert_bool(registered_scenes.has(scene_path)).is_true()


func test_world_spawners_are_populated_from_sorted_definitions() -> void:
	var game: Node = auto_free(Node.new())
	game.name = "Game"
	get_tree().root.add_child(game)
	var world: World = World.new()
	world.name = "World"
	var spawner_names: Dictionary = {
		"Characters": "CharacterSpawner",
		"Flora": "FloraSpawner",
		"Fauna": "FaunaMultiplayerSpawner",
		"WarpMonuments": "WarpMonumentSpawner",
		"Items": "ItemsMultiplayerSpawner",
		"Terra": "TerraMultiplayerSpawner",
	}
	for container_name: String in spawner_names:
		var container: Node3D = Node3D.new()
		container.name = container_name
		container.unique_name_in_owner = true
		world.add_child(container)
		container.owner = world
		var spawner: MultiplayerSpawner = MultiplayerSpawner.new()
		spawner.name = spawner_names[container_name]
		spawner.spawn_path = NodePath("../" + container_name)
		world.add_child(spawner)
		spawner.owner = world
	game.add_child(world)
	for container_name: String in spawner_names:
		var spawner: MultiplayerSpawner = world.get_node(spawner_names[container_name]) as MultiplayerSpawner
		var expected_paths: Array[String] = []
		for definition: EntityDef in EntityRegistry.get_definitions():
			if definition.container == StringName(container_name):
				expected_paths.append(definition.scene.resource_path)
		expected_paths.sort()
		var actual_paths: Array[String] = []
		for index: int in spawner.get_spawnable_scene_count():
			actual_paths.append(spawner.get_spawnable_scene(index))
		actual_paths.sort()
		assert_that(actual_paths).is_equal(expected_paths)


func test_missing_object_scenes_have_position_and_rotation_synchronizers() -> void:
	var scene_paths: Array[String] = [
		"res://src/acorn/acorn.tscn",
		"res://src/board/board.tscn",
		"res://src/cant/cant.tscn",
		"res://src/fence/fence.tscn",
		"res://src/spring/spring.tscn",
		"res://src/trinket/trinket.tscn",
	]
	for scene_path: String in scene_paths:
		var entity: Node = (load(scene_path) as PackedScene).instantiate()
		var synchronizer: MultiplayerSynchronizer = entity.get_node_or_null("MultiplayerSynchronizer") as MultiplayerSynchronizer
		assert_object(synchronizer).is_not_null()
		assert_bool(synchronizer.replication_config.has_property(NodePath(".:position"))).is_true()
		assert_bool(synchronizer.replication_config.has_property(NodePath(".:rotation"))).is_true()
		entity.free()