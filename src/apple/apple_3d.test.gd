class_name TestApple3D
extends GdUnitTestSuite

const SCENE_PATH: String = "res://src/apple/apple_3d.tscn"
const MAX_CONTACT_FRAMES: int = 180
const MAX_SLEEP_FRAMES: int = 180
var _runner: GdUnitSceneRunner
var _mock_game_root: Node

func before_test() -> void:
	# 1. Build the absolute tree path expected by the Apple3D @onready variables
	_mock_game_root = Node.new()
	_mock_game_root.name = "Game"

	var mock_world: World = World.new()
	mock_world.name = "World"

	# Add children that World expects as unique names
	var characters: Node = Node.new()
	characters.name = "Characters"
	mock_world.add_child(characters)
	characters.owner = mock_world
	characters.unique_name_in_owner = true

	var flora: Node = Node.new()
	flora.name = "Flora"
	mock_world.add_child(flora)
	flora.owner = mock_world
	flora.unique_name_in_owner = true

	var fauna: Node = Node.new()
	fauna.name = "Fauna"
	mock_world.add_child(fauna)
	fauna.owner = mock_world
	fauna.unique_name_in_owner = true

	var terra: Node = Node.new()
	terra.name = "Terra"
	mock_world.add_child(terra)
	terra.owner = mock_world
	terra.unique_name_in_owner = true

	var warp_monuments: Node = Node.new()
	warp_monuments.name = "WarpMonuments"
	mock_world.add_child(warp_monuments)
	warp_monuments.owner = mock_world
	warp_monuments.unique_name_in_owner = true

	var items: Node = Node3D.new()
	items.name = "Items"
	mock_world.add_child(items)

	# 2. Attach them to the engine root so $/root/Game/World exists
	var root = Engine.get_main_loop().root
	root.add_child(_mock_game_root)
	_mock_game_root.add_child(mock_world)

	# 3. Now initialize the runner safely without crash loops
	_runner = scene_runner(SCENE_PATH)
	if _runner == null:
		assert_bool(false).is_true().append_failure_message("failed to load scene")

func after_test() -> void:
	# Clean up the tree after every test to keep memory isolated
	if is_instance_valid(_mock_game_root):
		_mock_game_root.free()

func test_initial_state() -> void:
	var apple: Apple3D = _runner.scene() as Apple3D
	assert_bool(apple.freeze).is_false()
	assert_bool(apple.is_on_floor()).is_false()

func test_fall_deferred_state() -> void:
	var apple: Apple3D = _runner.scene() as Apple3D
	apple.freeze = true

	apple.fall()

	# Advance 2 frames to process set_deferred changes and physics steps
	_runner.simulate_frames(2)

	# FIX: your fall() function sets freeze to false, and freeze_mode to KINEMATIC
	assert_bool(apple.freeze).is_false()
	assert_int(apple.freeze_mode).is_equal(RigidBody3D.FREEZE_MODE_KINEMATIC)


func test_collision_and_sleeping_state() -> void:
	var apple: Apple3D = _runner.scene() as Apple3D
	# The contact normal remains world-space even when the body is rotated.
	apple.rotation.z = PI

	# Create a physical floor just below the apple's collision shape.
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var box_shape: BoxShape3D = BoxShape3D.new()

	box_shape.size = Vector3(10, 1, 10)
	floor_shape.shape = box_shape
	floor_body.add_child(floor_shape)
	_runner.scene().get_parent().add_child(floor_body)
	var apple_shape: SphereShape3D = apple.collision_shape_3d.shape as SphereShape3D
	var floor_top: float = apple.collision_shape_3d.global_position.y - apple_shape.radius - 0.01
	floor_body.global_position = Vector3(
		apple.global_position.x,
		floor_top - box_shape.size.y / 2.0,
		apple.global_position.z
	)

	# Enable physics and wait for contact independently of the sleep transition.
	apple.fall()
	for _frame: int in MAX_CONTACT_FRAMES:
		if apple.is_on_floor():
			break
		await get_tree().physics_frame
	assert_bool(apple.is_on_floor()).append_failure_message(
		"Apple did not report floor contact after %d frames (position: %s, velocity: %s)" % [
			MAX_CONTACT_FRAMES, apple.global_position, apple.linear_velocity
		]
	).is_true()

	for _frame: int in MAX_SLEEP_FRAMES:
		if apple.sleeping:
			break
		await get_tree().physics_frame
	assert_bool(apple.sleeping).append_failure_message(
		"Apple did not sleep within %d frames after floor contact" % MAX_SLEEP_FRAMES
	).is_true()
	assert_bool(apple.freeze).append_failure_message(
		"Apple did not freeze after entering the sleeping state"
	).is_true()

	# Clean up the runtime floor node
	floor_body.queue_free()


func test_serialization_data() -> void:
	var apple: Apple3D = _runner.scene() as Apple3D
	apple.name = "TestApple"

	var data: Dictionary = apple.get_data()
	assert_dict(data).contains_key_value("name", "TestApple")
	assert_dict(data).contains_keys(["transform"])

func test_physics_freeze_on_floor() -> void:
	var apple: Apple3D = _runner.scene() as Apple3D

	# Manually setup "stopped on floor" state
	apple._is_on_floor = true
	apple.linear_velocity = Vector3.ZERO
	apple.angular_velocity = Vector3.ZERO
	apple.freeze = false

	_runner.simulate_frames(1)
	assert_bool(apple.freeze).is_false()


func test_start_turn_falls_only_after_maturity() -> void:
	var apple: Apple3D = _runner.scene() as Apple3D
	apple.freeze = true
	apple.item.age.age = apple.maturity

	apple._start_turn([])
	assert_bool(apple.freeze).is_true()

	apple.item.age.age += 1
	apple._start_turn([])
	assert_bool(apple.freeze).is_false()
	assert_bool(apple.contact_monitor).is_true()
	assert_int(apple.max_contacts_reported).is_equal(4)


func test_start_turn_does_not_fall_when_on_floor() -> void:
	var apple: Apple3D = _runner.scene() as Apple3D
	apple._is_on_floor = true
	apple.item.age.age = apple.maturity + 1
	apple.freeze = true
	apple.contact_monitor = false
	apple.max_contacts_reported = 0

	apple._start_turn([])

	assert_bool(apple.freeze).is_true()
	assert_bool(apple.contact_monitor).is_false()
	assert_int(apple.max_contacts_reported).is_equal(0)


func test_pick_up_is_available_only_for_pick_up_subjects() -> void:
	var apple: Apple3D = _runner.scene() as Apple3D

	assert_that(apple.get_subject_verbs()).is_empty()
	assert_int(apple.get_object_verbs([Action.Verb.PICK_UP]).size()).is_equal(1)
	assert_that(apple.get_object_verbs([Action.Verb.UNKNOWN])).is_empty()
	var result: Dictionary = apple.pick_up(MarbleCharacter.INTERACT.RIGHT, [])
	assert_bool(result["success"]).is_true()
	assert_that(result["objects"]).is_equal([apple])


func test_calculate_warp_uses_closest_monument_or_default() -> void:
	var apple: Apple3D = _runner.scene() as Apple3D
	apple.position = Vector3.ZERO
	var near_monument: WarpMonument = WarpMonument.new()
	var far_monument: WarpMonument = WarpMonument.new()
	near_monument.add_child(near_monument.age)
	far_monument.add_child(far_monument.age)
	near_monument.position = Vector3(2.0, 0.0, 0.0)
	far_monument.position = Vector3(10.0, 0.0, 0.0)
	near_monument.warp_speed = 8
	far_monument.warp_speed = 60
	apple.warp_detector.warp_monuments = {"near": near_monument, "far": far_monument}

	apple.calculate_warp()
	var closest_warp_speed: float = apple.item.warp_speed

	apple.warp_detector.warp_monuments.clear()
	apple.calculate_warp()
	var default_warp_speed: float = apple.item.warp_speed
	near_monument.free()
	far_monument.free()

	assert_float(closest_warp_speed).is_equal(8.0)
	assert_float(default_warp_speed).is_equal(1.0)


func test_load_restores_transform_and_item_state() -> void:
	var apple: Apple3D = _runner.scene() as Apple3D
	var expected_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.0, 3.0))

	apple.load_pre_ready({"transform": var_to_str(expected_transform)})
	apple.load_post_ready({"age": 42.0, "warp_speed": 3.0, "turn": 7})

	assert_that(apple.transform).is_equal(expected_transform)
	assert_float(apple.item.age.age).is_equal(42.0)
	assert_float(apple.item.warp_speed).is_equal(3.0)
	assert_int(apple.turn).is_equal(7)
