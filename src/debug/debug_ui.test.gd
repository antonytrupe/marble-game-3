class_name DebugUITest
extends GdUnitTestSuite


func test_debug_and_info_messages_are_appended_to_label() -> void:
	var scene_root: Node = Node.new()
	scene_root.name = "DebugUI"
	scene_root.set_script(load("res://src/debug/debug_ui.gd"))
	var label: RichTextLabel = RichTextLabel.new()
	label.name = "DebugRichText"
	label.unique_name_in_owner = true
	scene_root.add_child(label)
	label.owner = scene_root
	var packed_scene: PackedScene = PackedScene.new()
	assert_int(packed_scene.pack(scene_root)).is_equal(OK)
	scene_root.free()
	var debug_ui: Node = packed_scene.instantiate()
	add_child(debug_ui)
	label = debug_ui.get_node("%DebugRichText")

	Debug.debug.emit(["debug message"])
	Debug.info.emit(["info message"])

	assert_str(label.get_parsed_text()).contains("debug message")
	assert_str(label.get_parsed_text()).contains("info message")