class_name EntityDef
extends Resource

@export var id: StringName
@export var chat_names: Array[StringName] = []
@export var scene: PackedScene
@export var container: StringName
@export var spawn_radius: float = 10.0
@export var radius_per_count: float = 0.0
@export var max_count: int = 100
@export var random_yaw: bool = false
@export var spawn_state: Dictionary = {}