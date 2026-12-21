extends TextEdit

const COMMANDS: Array[String] = [
	"persist", "loc", "pos", "position", "location", "s", "switch", "teleport", "tele", "spawn"
]
const SPAWN_ITEMS: Array[String] = [
	"tree", "trees", "monument", "warp", "saw", "saws", "board", "boards", "log", "logs", "axe",
	"mob", "monster", "mobs", "monsters", "stone", "stones", "rock", "rocks", "acorn", "acorns",
	"bush", "bushes", "apple", "apples", "spring", "character", "char", "characters", "fence",
	"cant", "cants", "trinket", "trinkets"
]

var _completion_options: Array[String] = []
var _completion_index: int = -1
var _last_completed_text: String = ""


static func get_command_completions(line: String) -> Array[String]:
	var completions: Array[String] = []
	if !line.begins_with("/"):
		return completions

	var command_separator: int = line.find(" ")
	if command_separator == -1:
		var command_prefix: String = line.substr(1).to_lower()
		for command: String in COMMANDS:
			if command.begins_with(command_prefix):
				completions.append("/" + command)
		return completions

	var command: String = line.substr(1, command_separator - 1).to_lower()
	if command != "spawn":
		return completions

	var item_prefix: String = line.substr(command_separator + 1).to_lower()
	if item_prefix.contains(" "):
		return completions
	for item: String in SPAWN_ITEMS:
		if item.begins_with(item_prefix):
			completions.append("/spawn " + item)
	return completions


func _gui_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and !event.echo and event.keycode == KEY_TAB:
		if _complete_command():
			accept_event()


func _complete_command() -> bool:
	var caret_line: int = get_caret_line()
	var caret_column: int = get_caret_column()
	var line: String = get_line(caret_line)
	if caret_column != line.length():
		return false

	if line == _last_completed_text and _completion_options.size() > 1:
		_completion_index = (_completion_index + 1) % _completion_options.size()
	else:
		_completion_options = get_command_completions(line)
		if _completion_options.is_empty():
			_last_completed_text = ""
			_completion_index = -1
			return false
		_completion_index = 0

	var completion: String = _completion_options[_completion_index]
	if _completion_options.size() == 1:
		completion += " "
	select(caret_line, 0, caret_line, caret_column)
	insert_text_at_caret(completion)
	_last_completed_text = get_line(caret_line)
	return true


func _input(_event: InputEvent) -> void:
	if Input.is_action_just_pressed("chat"):
		release_focus()
