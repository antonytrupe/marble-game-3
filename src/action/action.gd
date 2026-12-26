class_name Action
extends RefCounted

enum Verb {
	UNKNOWN = -1,
	CHOP = 0,
	PICK_UP = 1,
	SAW = 2,
	TRANSFER = 3,
	ATTACK = 4
}

const REASON_ACTOR_UNAVAILABLE: String = "actor_unavailable"
const REASON_ACTION_FAILED: String = "action_failed"
const REASON_INDIRECT_OBJECT_UNAVAILABLE: String = "indirect_object_unavailable"
const REASON_NOT_AUTHORITATIVE: String = "not_authoritative"
const REASON_OUT_OF_RANGE: String = "out_of_range"
const REASON_SUBJECT_OR_TARGET_UNAVAILABLE: String = "subject_or_target_unavailable"
const REASON_SUBJECT_UNAVAILABLE: String = "subject_unavailable"
const REASON_TARGET_UNAVAILABLE: String = "target_unavailable"
const REASON_TREE_ALREADY_FELLED: String = "tree_already_felled"
const REASON_UNSUPPORTED_ACTION: String = "unsupported_action"
const REASON_VERB_UNAVAILABLE: String = "verb_unavailable"

const FAILURE_TYPE_INVALID: String = "invalid"
const FAILURE_TYPE_TEMPORARY: String = "temporary"


static func get_verb_from_method(method_name: String) -> Verb:
	match method_name:
		"attack":
			return Verb.ATTACK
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
var failure_state: Dictionary = {}
var failure_queue_id: String = ""
var failure_placeholder: bool = false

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


func set_failure_state(state: Dictionary) -> bool:
	if failure_state == state:
		return false
	failure_state = state.duplicate()
	return true


func get_failure_key() -> String:
	var subject_id: int = subject.get_instance_id() if is_instance_valid(subject) else 0
	var object_id: int = object.get_instance_id() if is_instance_valid(object) else 0
	var indirect_object_id: int = (
		indirect_object.get_instance_id() if is_instance_valid(indirect_object) else 0
	)
	return "%s:%s:%s:%s:%s:%s" % [
		str(hand),
		str(subject_id),
		str(subject_verb.get_method()),
		str(object_id),
		str(object_verb.get_method()),
		str(indirect_object_id),
	]


func do() -> Dictionary:
	if not is_instance_valid(subject):
		return make_result(false, [], REASON_SUBJECT_UNAVAILABLE)
	if not is_instance_valid(object):
		return make_result(false, [], REASON_TARGET_UNAVAILABLE)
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
		return make_result(false, objects, o["reason"], o["failure_type"])
	var i: Dictionary = make_result(true)
	if indirect_object_verb:
		i = _normalize_verb_result(indirect_object_verb.call(hand, []))
	objects.append_array(i["objects"])
	return make_result(i["success"], objects, i["reason"], i["failure_type"])


static func make_result(
		success: bool,
		objects: Array = [],
		reason: String = "",
		failure_type: String = ""
) -> Dictionary:
	if success:
		return {"success": true, "objects": objects, "reason": "", "failure_type": ""}
	if reason.is_empty():
		reason = REASON_ACTION_FAILED
	if failure_type.is_empty():
		failure_type = get_failure_type(reason)
	return {
		"success": false,
		"objects": objects,
		"reason": reason,
		"failure_type": failure_type,
	}


static func get_failure_type(reason: String) -> String:
	if reason in [REASON_OUT_OF_RANGE, REASON_ACTION_FAILED]:
		return FAILURE_TYPE_TEMPORARY
	return FAILURE_TYPE_INVALID


static func get_failure_message(reason: String) -> String:
	match reason:
		REASON_SUBJECT_UNAVAILABLE:
			return "Required item unavailable."
		REASON_ACTOR_UNAVAILABLE:
			return "Actor or item unavailable."
		REASON_OUT_OF_RANGE:
			return "Out of range. Move closer."
		REASON_TARGET_UNAVAILABLE, REASON_SUBJECT_OR_TARGET_UNAVAILABLE:
			return "Target unavailable."
		REASON_INDIRECT_OBJECT_UNAVAILABLE:
			return "Target or item unavailable."
		REASON_TREE_ALREADY_FELLED:
			return "Tree felled. Choose another."
		REASON_UNSUPPORTED_ACTION, REASON_VERB_UNAVAILABLE:
			return "Action not permitted."
		REASON_NOT_AUTHORITATIVE:
			return "Could not verify. Retry."
		_:
			return "Action failed. Retry."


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
		var failure_type: String = ""
		if result.get("failure_type") is String:
			failure_type = result["failure_type"]
		return make_result(success, objects, reason, failure_type)
	if result is Array:
		return make_result(true, result)
	if result is bool:
		return make_result(result)
	return make_result(true)
