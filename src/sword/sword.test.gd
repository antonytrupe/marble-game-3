class_name SwordTest
extends GdUnitTestSuite


var SwordScene: PackedScene = load("res://src/sword/sword.tscn")


class AttackableTarget extends Node:
	func take_damage(_amount: float) -> void:
		pass


func test_pick_up() -> void:
	var instance: Sword = auto_free(SwordScene.instantiate())
	var result: Dictionary = instance.pick_up(MarbleCharacter.INTERACT.RIGHT, [])
	assert_bool(result["success"]).is_true()
	assert_that(result["objects"]).is_equal([instance])


func test_transfer() -> void:
	var instance: Sword = auto_free(SwordScene.instantiate())
	var result: Dictionary = instance.transfer(MarbleCharacter.INTERACT.RIGHT, [])
	assert_bool(result["success"]).is_true()
	assert_that(result["objects"]).is_empty()


func test_attack_rejects_empty_targets() -> void:
	var instance: Sword = auto_free(SwordScene.instantiate())
	var result: Dictionary = instance.attack(MarbleCharacter.INTERACT.RIGHT, [])
	assert_bool(result["success"]).is_false()
	assert_str(result["reason"]).is_equal(Action.REASON_TARGET_UNAVAILABLE)


func test_attack_rejects_target_without_take_damage() -> void:
	var instance: Sword = auto_free(SwordScene.instantiate())
	var target: Node = auto_free(Node.new())
	var result: Dictionary = instance.attack(MarbleCharacter.INTERACT.RIGHT, [target])
	assert_bool(result["success"]).is_false()
	assert_str(result["reason"]).is_equal(Action.REASON_VERB_UNAVAILABLE)


func test_attack_accepts_damageable_target() -> void:
	var instance: Sword = auto_free(SwordScene.instantiate())
	var target: AttackableTarget = auto_free(AttackableTarget.new())
	var result: Dictionary = instance.attack(MarbleCharacter.INTERACT.RIGHT, [target])
	assert_bool(result["success"]).is_true()
	assert_that(result["objects"]).is_empty()


func test_get_attack_damage_and_range() -> void:
	var instance: Sword = auto_free(SwordScene.instantiate())
	assert_float(instance.get_attack_damage()).is_equal(instance.damage)
	assert_float(instance.get_attack_range()).is_equal(instance.attack_range)


func test_get_object_verbs() -> void:
	var instance: Sword = auto_free(SwordScene.instantiate())
	var verbs: Array[Callable] = instance.get_object_verbs([Action.Verb.PICK_UP])
	assert_int(verbs.size()).is_equal(1)
	assert_that(Action.get_verb_from_method(verbs[0].get_method())).is_equal(Action.Verb.PICK_UP)

	verbs = instance.get_object_verbs([Action.Verb.UNKNOWN])
	assert_that(verbs).is_empty()


func test_get_subject_verbs() -> void:
	var instance: Sword = auto_free(SwordScene.instantiate())
	var verbs: Array[Callable] = instance.get_subject_verbs()
	var methods: Array = verbs.map(
		func(verb: Callable) -> Action.Verb: return Action.get_verb_from_method(verb.get_method())
	)
	assert_that(methods).contains(Action.Verb.ATTACK)
	assert_that(methods).contains(Action.Verb.TRANSFER)


func test_get_data() -> void:
	var instance: Sword = auto_free(SwordScene.instantiate())
	add_child(instance)
	instance.name = "TestSword"
	instance.marble_item.warp_speed = 2.5
	instance.marble_item.age.age = 10.0

	var data: Dictionary = instance.get_data()
	assert_that(data.get("name")).is_equal("TestSword")
	assert_that(data.get("parent")).is_equal(str(get_path()))
	assert_that(data.get("scene_file_path")).is_equal("res://src/sword/sword.tscn")
	assert_that(data.get("warp_speed")).is_equal(2.5)
	assert_that(data.get("age")).is_equal(10.0)
	assert_bool(data.has("transform")).is_true()


func test_load_pre_ready() -> void:
	var instance: Sword = auto_free(SwordScene.instantiate())
	var new_transform: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1, 2, 3))
	instance.load_pre_ready({"transform": var_to_str(new_transform)})
	assert_that(instance.transform).is_equal(new_transform)


func test_load_post_ready() -> void:
	var instance: Sword = auto_free(SwordScene.instantiate())
	add_child(instance)
	instance.load_post_ready({"age": 50.0, "warp_speed": 3.0})
	assert_that(instance.marble_item.age.age).is_equal(50.0)
	assert_that(instance.marble_item.warp_speed).is_equal(3.0)