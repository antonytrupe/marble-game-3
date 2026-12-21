class_name GameTest
extends GdUnitTestSuite


func test_read_text_file_returns_trimmed_contents_and_empty_for_missing_file() -> void:
	var game: Game = auto_free(Game.new())
	var content: String = game.read_text_file("res://build_number.txt")

	assert_str(content).is_not_empty()
	assert_str(content).is_equal(content.strip_edges())
	assert_str(game.read_text_file("res://src/game/missing-test-file.txt")).is_empty()


func test_debug_forwards_arguments_to_debug_signal() -> void:
	var game: Game = auto_free(Game.new())
	var received: Array[Array] = []
	Debug.debug.connect(func(args: Array) -> void: received.append(args), CONNECT_ONE_SHOT)

	game.debug("test", 7)

	assert_that(received).is_equal([["test", 7]])