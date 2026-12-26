class_name Sword
extends RigidBody3D

static func get_scene() -> PackedScene:
	return load("res://src/sword/sword.tscn") as PackedScene

@export_range(0.0, 1000.0, 1.0) var damage: float = 25.0
@export_range(0.0, 20.0, 0.1) var attack_range: float = 2.0

@onready var marble_item: MarbleItem = $MarbleItem


func pick_up(_hand: MarbleCharacter.INTERACT, _o: Array) -> Dictionary:
	return Action.make_result(true, [self])


func transfer(_hand: MarbleCharacter.INTERACT, _o: Array) -> Dictionary:
	return Action.make_result(true)


func attack(_hand: MarbleCharacter.INTERACT, targets: Array) -> Dictionary:
	if targets.is_empty() or not is_instance_valid(targets[0]):
		return Action.make_result(false, [], Action.REASON_TARGET_UNAVAILABLE)
	if not targets[0].has_method("take_damage"):
		return Action.make_result(false, [], Action.REASON_VERB_UNAVAILABLE)
	return Action.make_result(true)


func get_attack_damage() -> float:
	return damage


func get_attack_range() -> float:
	return attack_range


func get_object_verbs(subject_verbs: Array[Action.Verb]) -> Array[Callable]:
	if subject_verbs.has(Action.Verb.PICK_UP):
		return [pick_up]
	return []


func get_subject_verbs() -> Array[Callable]:
	return [attack, transfer]


func get_data() -> Dictionary:
	return {
		"name": name,
		"parent": str(get_parent().get_path()) if get_parent() else "",
		"scene_file_path": get_scene_file_path(),
		"warp_speed": marble_item.warp_speed,
		"age": marble_item.age.age,
		"transform": var_to_str(transform),
	}


func load_pre_ready(data: Dictionary) -> void:
	if "transform" in data:
		transform = str_to_var(data.transform)


func load_post_ready(data: Dictionary) -> void:
	if "turn" in data:
		marble_item.turn = data.turn
	if "age" in data:
		marble_item.age.age = data.age
	if "warp_speed" in data:
		marble_item.warp_speed = data.warp_speed
