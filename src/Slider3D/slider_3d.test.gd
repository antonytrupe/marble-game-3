class_name Slider3DTest
extends GdUnitTestSuite

const SLIDER_SCENE: PackedScene = preload("res://src/Slider3D/Slider3D.tscn")


func test_value_updates_label_signal_and_handle_position() -> void:
	var slider: Slider3D = SLIDER_SCENE.instantiate()
	slider.custom_values = [1, 2, 3, 4]
	slider.show_label = true
	add_child(slider)
	var emitted_values: Array[float] = []
	slider.value_changed.connect(func(new_value: float) -> void: emitted_values.append(new_value))

	slider.value = 3.0

	assert_str(slider.label_3d.text).is_equal("3.0")
	assert_that(emitted_values).is_equal([3.0])
	assert_float(slider.slider_ball.position.y).is_equal_approx(1.0, 0.0001)
	assert_bool(slider.label_3d.visible).is_true()


func test_update_value_maps_slider_position_to_custom_values() -> void:
	var slider: Slider3D = SLIDER_SCENE.instantiate()
	slider.custom_values = [2, 4, 6, 8]
	add_child(slider)

	slider.update_value(0.0)
	assert_float(slider.value).is_equal(2.0)
	slider.update_value(slider.max_distance)
	assert_float(slider.value).is_equal(8.0)


func test_left_click_starts_drag_and_left_release_ends_it() -> void:
	var slider: Slider3D = SLIDER_SCENE.instantiate()
	add_child(slider)
	var started: Array[bool] = []
	var ended: Array[bool] = []
	slider.drag_started.connect(func() -> void: started.append(true))
	slider.drag_ended.connect(func() -> void: ended.append(true))
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	slider._on_slider_ball_input_event(null, event, Vector3.ZERO, Vector3.UP, 0)
	assert_bool(slider.is_dragging).is_true()
	assert_that(started).has_size(1)

	event.pressed = false
	slider._input(event)
	assert_bool(slider.is_dragging).is_false()
	assert_that(ended).has_size(1)


func test_non_left_click_does_not_start_drag() -> void:
	var slider: Slider3D = SLIDER_SCENE.instantiate()
	add_child(slider)
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	slider._on_slider_ball_input_event(null, event, Vector3.ZERO, Vector3.UP, 0)

	assert_bool(slider.is_dragging).is_false()