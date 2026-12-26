class_name Acorn
extends Node3D

static func get_scene() -> PackedScene:
	return load("res://src/acorn/acorn.tscn") as PackedScene

func get_actions() -> Array:
	return ['pick_up', 'plant']

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass  # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass


func _physics_process(_delta: float) -> void:
	pass
	#if not is_on_floor():
	#velocity.y -= gravity * delta


func get_data() -> Dictionary:
	return {
		"name": name,
		"parent": str(get_parent().get_path()) if get_parent() else "",
		"scene_file_path": get_scene_file_path(),
		"transform": var_to_str(transform),
	}


func load_pre_ready(data: Dictionary) -> void:
	if "transform" in data:
		transform = str_to_var(data.transform)
