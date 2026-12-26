class_name ActionsWindowTest
extends GdUnitTestSuite


func _create_window() -> Dictionary:
	var actions_window: ActionsWindow = auto_free(ActionsWindow.new())
	var list: VBoxContainer = auto_free(VBoxContainer.new())
	add_child(list)
	var client: Client = mock(Client)
	var character: MarbleCharacter = mock(MarbleCharacter)
	client.current_character = character
	actions_window.set("client", client)
	actions_window.set("list", list)
	return {"window": actions_window, "list": list, "character": character}


func test_row_callbacks_forward_changes_to_current_character() -> void:
	var context: Dictionary = _create_window()
	var actions_window: ActionsWindow = context.window
	var character: MarbleCharacter = context.character

	actions_window._on_row_deleted(2)
	actions_window._on_row_moved(1, 3)
	actions_window._on_row_repeat_toggled(4, true)
	actions_window._on_forever_toggled(5, true)
	actions_window._on_count_value_changed(6, 8)

	verify(character).action_remove(2)
	verify(character).action_reorder(1, 3)
	verify(character).action_repeat(4, true)
	verify(character).action_forever(5, true)
	verify(character).action_count_changed(6, 8)


func test_update_actions_builds_rows_and_connects_row_signals() -> void:
	var context: Dictionary = _create_window()
	var actions_window: ActionsWindow = context.window
	var list: VBoxContainer = context.list
	var character: MarbleCharacter = context.character
	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT,
		null,
		Callable(self, "_dummy_action"),
		null,
		Callable(),
		null,
		Callable()
	)
	action.repeat = true
	action.forever = true
	action.count = 5
	action.failure_state = {
		"action_label": "Chop Oak",
		"goal_label": "Oak",
		"message": "Move closer and retry.",
		"failure_type": Action.FAILURE_TYPE_TEMPORARY,
		"reason": Action.REASON_OUT_OF_RANGE,
	}
	character.actions = [action]

	actions_window.update_actions()

	assert_int(list.get_child_count()).is_equal(1)
	var row: ActionHRow = list.get_child(0)
	assert_str(row.label.text).is_equal("_dummy_action")
	assert_bool(row.repeat.button_pressed).is_true()
	assert_bool(row.forever.button_pressed).is_true()
	assert_float(row.count.value).is_equal(5.0)
	assert_bool(row.failure.visible).is_true()
	assert_str(row.failure.text).is_equal("Move closer and retry.")
	assert_str(row.tooltip_text).is_equal("Move closer and retry.")

	row.row_deleted.emit(0)
	row.row_moved.emit(0, 1)
	row.repeat_toggled.emit(0, false)
	row.forever_toggled.emit(0, false)
	row.count_value_changed.emit(0, 3)
	verify(character).action_remove(0)
	verify(character).action_reorder(0, 1)
	verify(character).action_repeat(0, false)
	verify(character).action_forever(0, false)
	verify(character).action_count_changed(0, 3)


func _dummy_action() -> void:
	pass