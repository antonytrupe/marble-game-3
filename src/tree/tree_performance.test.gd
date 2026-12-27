class_name TreePerformanceTest
extends GdUnitTestSuite

const TREE_SCENE: PackedScene = preload("res://src/tree/tree.tscn")
const TREE_VISUAL_BATCH_SCRIPT: Script = preload("res://src/tree/tree_visual_batch.gd")
const TREE_COUNT: int = 1200
const GRID_COLUMNS: int = 40
const TREE_SPACING: float = 4.0
const FPS_SAMPLE_FRAMES: int = 60
const MINIMUM_FPS: float = 60.0

var _game: Node
var _world: World
var _flora: Node3D
var _camera: Camera3D
var _original_vsync_mode: int = -1


func before_test() -> void:
	if DisplayServer.get_name() == "headless":
		for test_case: Node in get_children():
			if test_case.has_method("do_skip"):
				test_case.call("do_skip", true, "Tree FPS benchmark requires a graphical renderer")
		return
	_original_vsync_mode = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_create_test_scene()


func after_test() -> void:
	if is_instance_valid(_game):
		get_tree().root.remove_child(_game)
		_game.free()
	if _original_vsync_mode >= 0:
		DisplayServer.window_set_vsync_mode(_original_vsync_mode)


func _create_test_scene() -> void:
	_game = Node.new()
	_game.name = "Game"
	_world = World.new()
	_world.name = "World"
	_world.process_mode = Node.PROCESS_MODE_DISABLED
	for child_name: String in ["Characters", "Flora", "Fauna", "Terra", "WarpMonuments", "Items"]:
		var child: Node3D = Node3D.new()
		child.name = child_name
		_world.add_child(child)
		child.owner = _world
		child.unique_name_in_owner = child_name != "Items"
	var tree_visual_batch: Node3D = Node3D.new()
	tree_visual_batch.name = "TreeVisualBatch"
	tree_visual_batch.set_script(TREE_VISUAL_BATCH_SCRIPT)
	_world.add_child(tree_visual_batch)
	_game.add_child(_world)
	_flora = _world.get_node("Flora") as Node3D
	var main_menu: Node = load("res://src/window/window.tscn").instantiate()
	main_menu.name = "MainMenu"
	_game.add_child(main_menu)
	_game.add_child(load("res://src/server/server.tscn").instantiate())
	_game.add_child(load("res://src/client/client.tscn").instantiate())

	var environment_node: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment_node.environment = environment
	_game.add_child(environment_node)

	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45.0, 0.0, 0.0)
	light.shadow_enabled = true
	_game.add_child(light)

	_camera = Camera3D.new()
	_camera.name = "TreePerformanceCamera"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 240.0
	_camera.far = 1000.0
	_camera.position = Vector3(0.0, 180.0, 180.0)
	_game.add_child(_camera)
	get_tree().root.add_child(_game)
	_camera.look_at(Vector3.ZERO)
	_camera.make_current()

	var grid_rows: int = ceili(float(TREE_COUNT) / float(GRID_COLUMNS))
	for tree_index: int in range(TREE_COUNT):
		var tree: MarbleTree = TREE_SCENE.instantiate() as MarbleTree
		var column: int = tree_index % GRID_COLUMNS
		var row: int = floori(float(tree_index) / float(GRID_COLUMNS))
		tree.name = "Tree_%04d" % tree_index
		tree.position = Vector3(
			(float(column) - float(GRID_COLUMNS - 1) / 2.0) * TREE_SPACING,
			0.0,
			(float(row) - float(grid_rows - 1) / 2.0) * TREE_SPACING
		)
		_flora.add_child(tree)


func test_1200_visible_trees_maintain_minimum_fps(_timeout = 180000) -> void:
	var trees: Array[Node] = []
	for child: Node in _flora.get_children():
		if child is MarbleTree:
			trees.append(child)
	assert_int(trees.size()).is_equal(TREE_COUNT)
	await get_tree().process_frame

	var visible_tree_count: int = 0
	for tree_node: Node in trees:
		var tree: MarbleTree = tree_node as MarbleTree
		if _camera.is_position_in_frustum(tree.global_position + Vector3.UP * 5.0):
			visible_tree_count += 1
	assert_int(visible_tree_count).is_equal(TREE_COUNT)
	var tree_visual_batch: Node = _world.get_node("TreeVisualBatch")
	assert_int(tree_visual_batch.call("get_trunk_stage_instance_count", 0)).is_equal(TREE_COUNT)
	assert_int(tree_visual_batch.call("get_leaf_instance_count", true)).is_equal(TREE_COUNT * 5)

	for _frame: int in range(FPS_SAMPLE_FRAMES):
		await get_tree().process_frame

	var sample_start_usec: int = Time.get_ticks_usec()
	for _frame: int in range(FPS_SAMPLE_FRAMES):
		await get_tree().process_frame
	var elapsed_seconds: float = float(Time.get_ticks_usec() - sample_start_usec) / 1000000.0
	var average_fps: float = float(FPS_SAMPLE_FRAMES) / elapsed_seconds
	print("FPS with %d visible trees: %.1f" % [TREE_COUNT, average_fps])
	assert_float(average_fps).append_failure_message(
		"Average FPS with %d visible trees was %.1f; expected at least %.1f" % [
			TREE_COUNT,
			average_fps,
			MINIMUM_FPS,
		]
	).is_greater_equal(MINIMUM_FPS)