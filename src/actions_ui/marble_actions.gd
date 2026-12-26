class_name ActionsWindow
extends Control

const ACTIONHROW_SCENE: PackedScene = preload("res://src/actions_ui/action_h_box.tscn")
const FAILURE_BLINK_COLOR: Color = Color(1.0, 0.45, 0.25, 1.0)

@onready var list: VBoxContainer = %VBoxContainer
@onready var client: Client = $/root/Game/Client

var _failure_blink_tween: Tween


func blink_failure() -> void:
	if _failure_blink_tween and _failure_blink_tween.is_running():
		return
	var marble_window: Control = get_node("MarbleWindow")
	marble_window.modulate = Color.WHITE
	_failure_blink_tween = create_tween()
	for _blink: int in range(3):
		_failure_blink_tween.tween_property(marble_window, "modulate", FAILURE_BLINK_COLOR, 0.12)
		_failure_blink_tween.tween_property(marble_window, "modulate", Color.WHITE, 0.12)


func _on_row_deleted(index: int) -> void:
	client.current_character.action_remove(index)


func _on_row_moved(from: int, to: int) -> void:
	client.current_character.action_reorder(from, to)


func _on_row_repeat_toggled(index: int, toggled_on: bool) -> void:
	client.current_character.action_repeat(index, toggled_on)


func _on_forever_toggled(index: int, toggled_on: bool) -> void:
	client.current_character.action_forever(index, toggled_on)


func _on_count_value_changed(index: int, count: int) -> void:
	client.current_character.action_count_changed(index, count)


func update_actions() -> void:
	for c: Node in list.get_children():
		list.remove_child(c)
		c.queue_free()
	for a: Action in client.current_character.actions:
		var aa: ActionHRow = ACTIONHROW_SCENE.instantiate()
		#aa.action = a
		list.add_child(aa)
		aa.set_failure_state(a.failure_state)
		aa.repeat.button_pressed = a.repeat
		aa.forever.button_pressed = a.forever
		aa.count.value = a.count
		aa.label.text = str(a.failure_state.get("action_label", "Failed action")) \
			if a.failure_placeholder else a.subject_verb.get_method()
		if a.failure_placeholder:
			aa.repeat.visible = false
			aa.forever.visible = false
			aa.count.visible = false
		aa.row_deleted.connect(_on_row_deleted)
		aa.row_moved.connect(_on_row_moved)
		aa.repeat_toggled.connect(_on_row_repeat_toggled)
		aa.forever_toggled.connect(_on_forever_toggled)
		aa.count_value_changed.connect(_on_count_value_changed)
