class_name Action
extends RefCounted

enum Verb {
	UNKNOWN = -1,
	CHOP = 0,
	PICK_UP = 1,
	SAW = 2,
	TRANSFER = 3
}

const REASON_ACTOR_UNAVAILABLE: String = "actor_unavailable"
const REASON_INDIRECT_OBJECT_UNAVAILABLE: String = "indirect_object_unavailable"
const REASON_NOT_AUTHORITATIVE: String = "not_authoritative"
const REASON_OUT_OF_RANGE: String = "out_of_range"
const REASON_SUBJECT_OR_TARGET_UNAVAILABLE: String = "subject_or_target_unavailable"
const REASON_SUBJECT_UNAVAILABLE: String = "subject_unavailable"
const REASON_TARGET_UNAVAILABLE: String = "target_unavailable"
const REASON_TREE_ALREADY_FELLED: String = "tree_already_felled"
const REASON_UNSUPPORTED_ACTION: String = "unsupported_action"
const REASON_VERB_UNAVAILABLE: String = "verb_unavailable"


static func get_verb_from_method(method_name: String) -> Verb:
	match method_name:
		"chop":
			return Verb.CHOP
		"pick_up":
			return Verb.PICK_UP
		"saw":
			return Verb.SAW
		"transfer":
			return Verb.TRANSFER
		_:
			return Verb.UNKNOWN

var subject: Object
var subject_verb: Callable
var object_verb: Callable
var indirect_object_verb: Callable
var object: Object
var indirect_object: Object
var hand: MarbleCharacter.INTERACT
var validator: Callable = Callable()
var interaction_point: Vector3
var has_interaction_point: bool = false
var repeat: bool = false
var forever: bool = false
var count: int = 1

@warning_ignore("shadowed_variable")
func _init(hand: MarbleCharacter.INTERACT,
		subject: Object, subject_verb: Callable,
		object: Object, object_verb: Callable,
		indirect_object: Object, indirect_object_verb: Callable,
		action_validator: Callable = Callable()) -> void:
	self.hand = hand
	self.subject = subject
	self.subject_verb = subject_verb
	self.object_verb = object_verb
	self.object = object
	self.indirect_object = indirect_object
	self.indirect_object_verb = indirect_object_verb
	validator = action_validator


func equals(other: Action) -> bool:
	return self.hand == other.hand and \
			self.subject == other.subject and \
			self.object == other.object and \
			self.indirect_object == other.indirect_object and \
			self.subject_verb == other.subject_verb and \
			self.object_verb == other.object_verb and \
			self.indirect_object_verb == other.indirect_object_verb
# self.repeat == other.repeat and \
# self.forever == other.forever and \
# self.count == other.count and \


func do() -> Dictionary:
	if not is_instance_valid(subject) or not is_instance_valid(object):
		return make_result(false, [], REASON_SUBJECT_OR_TARGET_UNAVAILABLE)
	if not subject_verb.is_valid() or not object_verb.is_valid():
		return make_result(false, [], REASON_VERB_UNAVAILABLE)
	if not indirect_object_verb.is_null():
		if not is_instance_valid(indirect_object) or not indirect_object_verb.is_valid():
			return make_result(false, [], REASON_INDIRECT_OBJECT_UNAVAILABLE)
	if not validator.is_null():
		if not validator.is_valid():
			return make_result(false, [], REASON_ACTOR_UNAVAILABLE)
		var validation: Dictionary = _normalize_verb_result(validator.call(self))
		if not validation["success"]:
			return validation
	if object.has_method("can_perform_action"):
		var target_validation: Dictionary = _normalize_verb_result(
			object.call("can_perform_action", get_verb_from_method(object_verb.get_method()))
		)
		if not target_validation["success"]:
			return target_validation
	print("%s %s %s" % [subject.name, subject_verb.get_method(), object.name])
	var s: Dictionary = _normalize_verb_result(subject_verb.call(hand, [object]))
	if not s["success"]:
		return s
	var o: Dictionary = _normalize_verb_result(object_verb.call(hand, [subject]))
	var objects: Array = []
	objects.append_array(s["objects"])
	objects.append_array(o["objects"])
	if not o["success"]:
		return make_result(false, objects, o["reason"])
	var i: Dictionary = make_result(true)
	if indirect_object_verb:
		i = _normalize_verb_result(indirect_object_verb.call(hand, []))
	objects.append_array(i["objects"])
	return make_result(i["success"], objects, i["reason"])


static func make_result(success: bool, objects: Array = [], reason: String = "") -> Dictionary:
	return {"success": success, "objects": objects, "reason": reason}


func _normalize_verb_result(result: Variant) -> Dictionary:
	if result is Dictionary:
		var success: bool = true
		if result.get("success") is bool:
			success = result["success"]
		var objects: Array = []
		if result.get("objects") is Array:
			objects = result["objects"]
		var reason: String = ""
		if result.get("reason") is String:
			reason = result["reason"]
		return make_result(success, objects, reason)
	if result is Array:
		return make_result(true, result)
	if result is bool:
		return make_result(result)
	return make_result(true)
