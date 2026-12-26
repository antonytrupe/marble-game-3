class_name Cant
extends RigidBody3D

const SCENE: PackedScene = preload("res://src/cant/cant.tscn")

@onready var server: Server = $/root/Game/Server

func debug(...args: Array) -> void:
	Debug.debug.emit(args)


func pick_up(_hand: MarbleCharacter.INTERACT, _o: Array) -> Dictionary:
	return Action.make_result(true, [self])


func get_object_verbs(subject_verbs: Array[Action.Verb]) -> Array[Callable]:
	var verbs: Array[Callable] = []
	if subject_verbs.has(Action.Verb.SAW):
		verbs.append(saw)
	if subject_verbs.has(Action.Verb.PICK_UP):
		verbs.append(pick_up)
	return verbs


func saw(_hand: MarbleCharacter.INTERACT, _o: Array) -> Dictionary:
	debug('log saw')
	server.spawn_board(transform, scale.x)
	var entity_key: String = Persistance.get_entity_key_for(self)
	queue_free()
	Persistance.delete.emit(entity_key)
	return Action.make_result(true)


func load_pre_ready(data: Dictionary) -> void:
	if "transform" in data:
		transform = str_to_var(data.transform)


func get_data() -> Dictionary:
	var data: Dictionary = {
		"name": name,
		"parent": str(get_parent().get_path()) if get_parent() else "",
		"scene_file_path": get_scene_file_path(),
		"transform": var_to_str(transform),
		#"age": age.age,
		#"log_scale":log_scale
	}
	return data
