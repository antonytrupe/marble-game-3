class_name ChatInputTest
extends GdUnitTestSuite

const ChatInputScript = preload("res://src/client/chat_input.gd")


func after_test() -> void:
	Input.action_release("chat")


func test_completes_command_aliases() -> void:
	assert_that(ChatInputScript.get_command_completions("/tele")).is_equal(["/teleport", "/tele"])


func test_completes_spawn_items() -> void:
	assert_that(ChatInputScript.get_command_completions("/spawn t")).is_equal([
		"/spawn tree", "/spawn trees", "/spawn trinket", "/spawn trinkets"
	])


func test_does_not_complete_regular_chat() -> void:
	assert_that(ChatInputScript.get_command_completions("hello")).is_empty()


func test_completes_unique_command_with_trailing_space() -> void:
	var input: TextEdit = auto_free(ChatInputScript.new())
	input.text = "/spa"
	input.set_caret_column(input.text.length())

	assert_bool(input._complete_command()).is_true()
	assert_str(input.text).is_equal("/spawn ")


func test_cycles_through_ambiguous_command_matches() -> void:
	var input: TextEdit = auto_free(ChatInputScript.new())
	input.text = "/tele"
	input.set_caret_column(input.text.length())

	input._complete_command()
	assert_str(input.text).is_equal("/teleport")
	input._complete_command()
	assert_str(input.text).is_equal("/tele")


func test_gui_input_completes_tab_and_ignores_echoes() -> void:
	var input: TextEdit = auto_free(ChatInputScript.new())
	add_child(input)
	input.text = "/spa"
	input.set_caret_column(input.text.length())
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_TAB
	event.pressed = true

	input._gui_input(event)
	assert_str(input.text).is_equal("/spawn ")

	input.text = "/tele"
	input.set_caret_column(input.text.length())
	event.echo = true
	input._gui_input(event)
	assert_str(input.text).is_equal("/tele")


func test_input_releases_focus_when_chat_action_is_pressed() -> void:
	var input: TextEdit = auto_free(ChatInputScript.new())
	add_child(input)
	input.grab_focus()
	assert_bool(input.has_focus()).is_true()
	input._input(InputEventKey.new())
	assert_bool(input.has_focus()).is_true()

	Input.action_press("chat")
	input._input(InputEventKey.new())
	assert_bool(input.has_focus()).is_false()