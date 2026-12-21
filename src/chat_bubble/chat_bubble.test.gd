class_name BubbleTest
extends GdUnitTestSuite

const BUBBLE_SCENE: PackedScene = preload("res://src/chat_bubble/ChatBubble.tscn")


func test_ready_sets_text_and_process_moves_and_expires_bubble() -> void:
	var bubble: Bubble = BUBBLE_SCENE.instantiate()
	bubble.text = "Test message"
	add_child(bubble)

	assert_str(bubble.label.text).is_equal("Test message")

	bubble.start = Time.get_ticks_msec() - 5000
	bubble._process(0.0)
	assert_float(bubble.position.y).is_equal_approx(0.5, 0.01)
	assert_bool(bubble.is_queued_for_deletion()).is_false()

	bubble.start = Time.get_ticks_msec() - 12001
	bubble._process(0.0)
	assert_bool(bubble.is_queued_for_deletion()).is_true()