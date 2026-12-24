class_name Action
extends RefCounted

var subject: Object
var subject_verb: Callable
var object_verb: Callable
var indirect_object_verb: Callable
var object: Object
var indirect_object: Object
var hand: MarbleCharacter.INTERACT
var repeat: bool = false
var forever: bool = false
var count: int = 1

@warning_ignore("shadowed_variable")
func _init(hand: MarbleCharacter.INTERACT,
		subject: Object, subject_verb: Callable,
		object: Object, object_verb: Callable,
		indirect_object: Object, indirect_object_verb: Callable) -> void:
	self.hand = hand
	self.subject = subject
	self.subject_verb = subject_verb
	self.object_verb = object_verb
	self.object = object
	self.indirect_object = indirect_object
	self.indirect_object_verb = indirect_object_verb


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
	if not subject or not object:
		print()
		return make_result(false)
	print("%s %s %s" % [subject.name, subject_verb.get_method(), object.name])
	var s: Dictionary = _normalize_verb_result(subject_verb.call(hand, [object]))
	var o: Dictionary = _normalize_verb_result(object_verb.call(hand, [subject]))
	var i: Dictionary = make_result(true)
	if indirect_object_verb:
		i = _normalize_verb_result(indirect_object_verb.call(hand, []))
	var objects: Array = []
	objects.append_array(s["objects"])
	objects.append_array(o["objects"])
	objects.append_array(i["objects"])
	return make_result(s["success"] and o["success"] and i["success"], objects)


static func make_result(success: bool, objects: Array = []) -> Dictionary:
	return {"success": success, "objects": objects}


func _normalize_verb_result(result: Variant) -> Dictionary:
	if result is Dictionary:
		var success: bool = true
		if result.get("success") is bool:
			success = result["success"]
		var objects: Array = []
		if result.get("objects") is Array:
			objects = result["objects"]
		return make_result(success, objects)
	if result is Array:
		return make_result(true, result)
	if result is bool:
		return make_result(result)
	return make_result(true)
