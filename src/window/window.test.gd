class_name MarbleWindowTest
extends GdUnitTestSuite


func test_mouse_motion_resizes_window_for_each_drag_mode() -> void:
	var cases: Array[Dictionary] = [
		{"mode": MarbleWindow.MODE.NONE, "position": Vector2(10.0, 20.0), "size": Vector2(100.0, 80.0)},
		{"mode": MarbleWindow.MODE.TOP_LEFT, "position": Vector2(14.0, 17.0), "size": Vector2(96.0, 83.0)},
		{"mode": MarbleWindow.MODE.TOP, "position": Vector2(14.0, 17.0), "size": Vector2(100.0, 80.0)},
		{"mode": MarbleWindow.MODE.TOP_RIGHT, "position": Vector2(10.0, 17.0), "size": Vector2(104.0, 83.0)},
		{"mode": MarbleWindow.MODE.RIGHT, "position": Vector2(10.0, 20.0), "size": Vector2(104.0, 80.0)},
		{"mode": MarbleWindow.MODE.BOTTOM_RIGHT, "position": Vector2(10.0, 20.0), "size": Vector2(104.0, 77.0)},
		{"mode": MarbleWindow.MODE.BOTTOM, "position": Vector2(10.0, 20.0), "size": Vector2(100.0, 77.0)},
		{"mode": MarbleWindow.MODE.BOTTOM_LEFT, "position": Vector2(14.0, 20.0), "size": Vector2(96.0, 77.0)},
		{"mode": MarbleWindow.MODE.LEFT, "position": Vector2(14.0, 20.0), "size": Vector2(96.0, 80.0)},
	]
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(4.0, -3.0)

	for test_case: Dictionary in cases:
		var window: MarbleWindow = auto_free(MarbleWindow.new())
		window.position = Vector2(10.0, 20.0)
		window.size = Vector2(100.0, 80.0)
		window.drag_mode = test_case.mode
		window._input(motion)

		assert_that(window.position).is_equal(test_case.position)
		assert_that(window.size).is_equal(test_case.size)


func _test_center_anchored_resize_halves_position_adjustment() -> void:
	var cases: Array[Dictionary] = [
		{"mode": MarbleWindow.MODE.TOP_LEFT, "position": Vector2(12.0, 18.5), "size": Vector2(96.0, 83.0)},
		{"mode": MarbleWindow.MODE.TOP_RIGHT, "position": Vector2(10.0, 18.5), "size": Vector2(104.0, 83.0)},
		{"mode": MarbleWindow.MODE.BOTTOM_LEFT, "position": Vector2(12.0, 20.0), "size": Vector2(96.0, 77.0)},
		{"mode": MarbleWindow.MODE.LEFT, "position": Vector2(12.0, 20.0), "size": Vector2(96.0, 80.0)},
	]
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(4.0, -3.0)

	for test_case: Dictionary in cases:
		var window: MarbleWindow = auto_free(MarbleWindow.new())
		window.position = Vector2(10.0, 20.0)
		window.size = Vector2(100.0, 80.0)
		window.anchor_left = 0.5
		window.anchor_top = 0.5
		window.anchor_right = 0.5
		window.anchor_bottom = 0.5
		window.drag_mode = test_case.mode
		window._input(motion)

		assert_that(window.position).is_equal(test_case.position)
		assert_that(window.size).is_equal(test_case.size)


func _test_top_right_anchored_resize_doubles_position_adjustment() -> void:
	var cases: Array[Dictionary] = [
		{"mode": MarbleWindow.MODE.TOP_LEFT, "position": Vector2(18.0, 14.0), "size": Vector2(96.0, 83.0)},
		{"mode": MarbleWindow.MODE.TOP_RIGHT, "position": Vector2(10.0, 14.0), "size": Vector2(104.0, 83.0)},
		{"mode": MarbleWindow.MODE.BOTTOM_LEFT, "position": Vector2(18.0, 20.0), "size": Vector2(96.0, 77.0)},
		{"mode": MarbleWindow.MODE.LEFT, "position": Vector2(18.0, 20.0), "size": Vector2(96.0, 80.0)},
	]
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(4.0, -3.0)

	for test_case: Dictionary in cases:
		var window: MarbleWindow = auto_free(MarbleWindow.new())
		window.position = Vector2(10.0, 20.0)
		window.size = Vector2(100.0, 80.0)
		window.anchor_left = 1.0
		window.anchor_top = 0.0
		window.anchor_right = 1.0
		window.anchor_bottom = 0.0
		window.drag_mode = test_case.mode
		window._input(motion)

		assert_that(window.position).is_equal(test_case.position)
		assert_that(window.size).is_equal(test_case.size)


func test_each_resize_handle_starts_its_matching_drag_mode() -> void:
	var window: MarbleWindow = auto_free(MarbleWindow.new())
	var cases: Array[Dictionary] = [
		{"handler": "_on_top_left_gui_input", "mode": MarbleWindow.MODE.TOP_LEFT},
		{"handler": "_on_top_gui_input", "mode": MarbleWindow.MODE.TOP},
		{"handler": "_on_top_right_gui_input", "mode": MarbleWindow.MODE.TOP_RIGHT},
		{"handler": "_on_right_gui_input", "mode": MarbleWindow.MODE.RIGHT},
		{"handler": "_on_bottom_right_gui_input", "mode": MarbleWindow.MODE.BOTTOM_RIGHT},
		{"handler": "_on_bottom_gui_input", "mode": MarbleWindow.MODE.BOTTOM},
		{"handler": "_on_bottom_left_gui_input", "mode": MarbleWindow.MODE.BOTTOM_LEFT},
		{"handler": "_on_left_gui_input", "mode": MarbleWindow.MODE.LEFT},
	]
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true

	for test_case: Dictionary in cases:
		window.drag_mode = MarbleWindow.MODE.NONE
		Callable(window, test_case.handler).call(press)
		assert_that(window.drag_mode).is_equal(test_case.mode)


func test_resize_handle_ignores_non_left_presses_and_releases() -> void:
	var window: MarbleWindow = auto_free(MarbleWindow.new())
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	window._on_top_left_gui_input(event)
	assert_that(window.drag_mode).is_equal(MarbleWindow.MODE.NONE)

	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = false
	window._on_top_left_gui_input(event)
	assert_that(window.drag_mode).is_equal(MarbleWindow.MODE.NONE)


func test_only_left_mouse_release_stops_dragging() -> void:
	var window: MarbleWindow = auto_free(MarbleWindow.new())
	var release: InputEventMouseButton = InputEventMouseButton.new()
	release.pressed = false
	release.button_index = MOUSE_BUTTON_RIGHT
	window.drag_mode = MarbleWindow.MODE.LEFT
	window._input(release)
	assert_that(window.drag_mode).is_equal(MarbleWindow.MODE.LEFT)

	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = true
	window._input(release)
	assert_that(window.drag_mode).is_equal(MarbleWindow.MODE.LEFT)

	release.pressed = false
	window._input(release)
	assert_that(window.drag_mode).is_equal(MarbleWindow.MODE.NONE)
