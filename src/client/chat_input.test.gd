class_name ChatInputTest
extends GdUnitTestSuite

const ChatInputScript = preload("res://src/client/chat_input.gd")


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