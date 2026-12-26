class_name Game
extends Node

#PlayTest app id: 4041750
#live app id: 4041660

@onready var client: Client = %Client
@onready var main_menu: MarbleWindow = %MainMenu


func debug(...args: Array) -> void:
	Debug.debug.emit(args)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		print("game quit")
		_quit_tree(get_tree())


func _quit_tree(tree: Object) -> void:
	tree.call("quit")


func _ready() -> void:
	get_tree().auto_accept_quit = false
	_report_steam_status(Steam.isSteamRunning())
	debug("Steam app ID: ", Steam.getAppID())

	var build_number_path: String = "res://build_number.txt"  # The path to your file in the Godot project
	_report_version("Build Version: ", read_text_file(build_number_path))

	var commit_number_path: String = "res://commit_number.txt"  # The path to your file in the Godot project
	_report_version("Commit Number: ", read_text_file(commit_number_path))

	_handle_connect_lobby(OS.get_cmdline_args())


func _report_steam_status(is_running: bool) -> void:
	if is_running:
		debug("steam is running")
	else:
		debug("steam is not running")


func _report_version(label: String, version: String) -> void:
	if version != "":
		debug(label + version)


func _handle_connect_lobby(command_args: Array) -> void:
	if command_args.size() >= 2 and command_args[0] == "+connect_lobby":
		var lobby_id: int = int(command_args[1])
		main_menu.visible = true
		client.join_lobby(lobby_id)


func _process(_delta: float) -> void:
	Steam.run_callbacks()


func read_text_file(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		# Check for errors opening the file
		debug("Failed to open file: ", path, " Error code: ", FileAccess.get_open_error())
		return ""

	var content: String = file.get_as_text()
	file.close()
	return content.strip_edges()  # Use strip_edges() to remove any extra newlines or whitespace
