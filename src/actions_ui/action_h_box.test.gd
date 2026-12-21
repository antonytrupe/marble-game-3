class_name ActionHRowTest
extends GdUnitTestSuite

const ROW_SCENE: PackedScene = preload("res://src/actions_ui/action_h_box.tscn")


func test_row_accepts_and_performs_drops_from_siblings() -> void:
	var parent: VBoxContainer = VBoxContainer.new()
	add_child(parent)
	var dragged_control: Control = Control.new()
	dragged_control.visible = false
	parent.add_child(dragged_control)
	var row: ActionHRow = ROW_SCENE.instantiate()
	parent.add_child(row)
	var moved: Array[Vector2i] = []
	row.row_moved.connect(func(from: int, to: int) -> void: moved.append(Vector2i(from, to)))

	assert_bool(row.drop_indicator.visible).is_false()
	assert_int(row.mouse_filter).is_equal(Control.MOUSE_FILTER_PASS)
	assert_bool(row._can_drop_data(Vector2.ZERO, dragged_control)).is_true()
	assert_bool(row.drop_indicator.visible).is_true()
	row._drop_data(Vector2.ZERO, dragged_control)

	assert_that(moved).is_equal([Vector2i(0, 1)])
	assert_object(parent.get_child(1)).is_same(dragged_control)
	assert_bool(dragged_control.visible).is_true()
	assert_bool(row.drop_indicator.visible).is_false()


func test_row_rejects_controls_from_other_parents() -> void:
	var parent: VBoxContainer = VBoxContainer.new()
	var other_parent: VBoxContainer = VBoxContainer.new()
	add_child(parent)
	add_child(other_parent)
	var row: ActionHRow = ROW_SCENE.instantiate()
	parent.add_child(row)
	var unrelated_control: Control = Control.new()
	other_parent.add_child(unrelated_control)

	assert_bool(row._can_drop_data(Vector2.ZERO, unrelated_control)).is_false()
	assert_bool(row._can_drop_data(Vector2.ZERO, "not a control")).is_false()

	row.drop_indicator.visible = true
	row._notification(Control.NOTIFICATION_DRAG_END)
	assert_bool(row.drop_indicator.visible).is_false()
	row.drop_indicator.visible = true
	row._notification(Control.NOTIFICATION_MOUSE_EXIT)
	assert_bool(row.drop_indicator.visible).is_false()


func test_repeat_forever_and_count_changes_emit_current_row_index() -> void:
	var parent: VBoxContainer = VBoxContainer.new()
	add_child(parent)
	parent.add_child(Control.new())
	var row: ActionHRow = ROW_SCENE.instantiate()
	parent.add_child(row)
	var repeat_changes: Array[Vector2i] = []
	var forever_changes: Array[Vector2i] = []
	var count_changes: Array[Vector2i] = []
	row.repeat_toggled.connect(func(index: int, enabled: bool) -> void: repeat_changes.append(Vector2i(index, int(enabled))))
	row.forever_toggled.connect(func(index: int, enabled: bool) -> void: forever_changes.append(Vector2i(index, int(enabled))))
	row.count_value_changed.connect(func(index: int, value: int) -> void: count_changes.append(Vector2i(index, value)))

	row._on_repeat_toggled(true)
	assert_bool(row.count.visible).is_true()
	assert_bool(row.forever.visible).is_true()
	row._on_forever_toggled(true)
	assert_bool(row.count.visible).is_false()
	row._on_count_value_changed(7.0)

	assert_that(repeat_changes).is_equal([Vector2i(1, 1)])
	assert_that(forever_changes).is_equal([Vector2i(1, 1)])
	assert_that(count_changes).is_equal([Vector2i(1, 7)])


func test_cancel_emits_row_index_and_queues_row_for_deletion() -> void:
	var parent: VBoxContainer = VBoxContainer.new()
	add_child(parent)
	parent.add_child(Control.new())
	var row: ActionHRow = ROW_SCENE.instantiate()
	parent.add_child(row)
	var deleted_indices: Array[int] = []
	row.row_deleted.connect(func(index: int) -> void: deleted_indices.append(index))

	row._on_cancel_pressed()

	assert_that(deleted_indices).is_equal([1])
	assert_bool(row.is_queued_for_deletion()).is_true()