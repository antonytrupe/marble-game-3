class_name FpsLabelTest
extends GdUnitTestSuite


func test_process_displays_current_fps() -> void:
	var label: RichTextLabel = auto_free(RichTextLabel.new())
	label.set_script(load("res://src/game/rich_text_label.gd"))
	var expected_text: String = "FPS: %d" % Engine.get_frames_per_second()

	label._process(0.0)

	assert_str(label.text).is_equal(expected_text)