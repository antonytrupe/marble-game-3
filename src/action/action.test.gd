class_name ActionTest
extends GdUnitTestSuite


class ActionActor extends RefCounted:
	var name: String
	var result: bool
	var calls: int = 0

	func _init(actor_name: String, action_result: bool = true) -> void:
		name = actor_name
		result = action_result

	func perform(_hand: MarbleCharacter.INTERACT, _objects: Array) -> Dictionary:
		calls += 1
		return Action.make_result(result, [self])

	func perform_with_array_result(_hand: MarbleCharacter.INTERACT, _objects: Array) -> Array:
		calls += 1
		return [self]

	func perform_with_failure(_hand: MarbleCharacter.INTERACT, _objects: Array) -> Dictionary:
		calls += 1
		return Action.make_result(false, [self], Action.REASON_ACTION_FAILED, Action.FAILURE_TYPE_INVALID)


class ActionValidator extends RefCounted:
	var result: Dictionary
	var calls: int = 0

	func _init(validation_result: Dictionary) -> void:
		result = validation_result

	func validate(_action: Action) -> Dictionary:
		calls += 1
		return result


func test_verb_enum_maps_callable_method_names() -> void:
	assert_that(Action.get_verb_from_method("attack")).is_equal(Action.Verb.ATTACK)
	assert_that(Action.get_verb_from_method("chop")).is_equal(Action.Verb.CHOP)
	assert_that(Action.get_verb_from_method("pick_up")).is_equal(Action.Verb.PICK_UP)
	assert_that(Action.get_verb_from_method("saw")).is_equal(Action.Verb.SAW)
	assert_that(Action.get_verb_from_method("transfer")).is_equal(Action.Verb.TRANSFER)
	assert_that(Action.get_verb_from_method("unknown")).is_equal(Action.Verb.UNKNOWN)


func test_do_invokes_all_verbs_and_returns_combined_result() -> void:
	var subject: ActionActor = ActionActor.new("subject")
	var object: ActionActor = ActionActor.new("object")
	var indirect_object: ActionActor = ActionActor.new("indirect")
	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT,
		subject,
		Callable(subject, "perform"),
		object,
		Callable(object, "perform"),
		indirect_object,
		Callable(indirect_object, "perform")
	)

	var result: Dictionary = action.do()
	assert_bool(result["success"]).is_true()
	assert_that(result["objects"]).is_equal([subject, object, indirect_object])
	assert_int(subject.calls).is_equal(1)
	assert_int(object.calls).is_equal(1)
	assert_int(indirect_object.calls).is_equal(1)


func test_do_accepts_array_results_from_verbs() -> void:
	var subject: ActionActor = ActionActor.new("subject")
	var object: ActionActor = ActionActor.new("object")
	var indirect_object: ActionActor = ActionActor.new("indirect")
	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT,
		subject,
		Callable(subject, "perform_with_array_result"),
		object,
		Callable(object, "perform_with_array_result"),
		indirect_object,
		Callable(indirect_object, "perform_with_array_result")
	)

	var result: Dictionary = action.do()
	assert_bool(result["success"]).is_true()
	assert_that(result["objects"]).is_equal([subject, object, indirect_object])
	assert_int(subject.calls).is_equal(1)
	assert_int(object.calls).is_equal(1)
	assert_int(indirect_object.calls).is_equal(1)


func test_do_succeeds_without_an_indirect_object_verb() -> void:
	var subject: ActionActor = ActionActor.new("subject")
	var object: ActionActor = ActionActor.new("object")
	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT,
		subject,
		Callable(subject, "perform"),
		object,
		Callable(object, "perform"),
		null,
		Callable()
	)

	var result: Dictionary = action.do()
	assert_bool(result["success"]).is_true()
	assert_that(result["objects"]).is_equal([subject, object])


func test_do_returns_failure_when_a_verb_fails() -> void:
	var subject: ActionActor = ActionActor.new("subject", false)
	var object: ActionActor = ActionActor.new("object")
	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT,
		subject,
		Callable(subject, "perform"),
		object,
		Callable(object, "perform"),
		null,
		Callable()
	)

	var result: Dictionary = action.do()
	assert_bool(result["success"]).is_false()
	assert_that(result["objects"]).is_equal([subject])
	assert_int(subject.calls).is_equal(1)
	assert_int(object.calls).is_equal(0)


func test_do_preserves_server_failure_type_from_object_verb() -> void:
	var subject: ActionActor = ActionActor.new("subject")
	var object: ActionActor = ActionActor.new("object")
	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT,
		subject,
		Callable(subject, "perform"),
		object,
		Callable(object, "perform_with_failure"),
		null,
		Callable()
	)

	var result: Dictionary = action.do()
	assert_bool(result["success"]).is_false()
	assert_str(result["failure_type"]).is_equal(Action.FAILURE_TYPE_INVALID)


func test_do_returns_execution_validation_failure_without_running_verbs() -> void:
	var subject: ActionActor = ActionActor.new("subject")
	var object: ActionActor = ActionActor.new("object")
	var validator: ActionValidator = ActionValidator.new(
		Action.make_result(false, [], Action.REASON_OUT_OF_RANGE)
	)
	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT,
		subject,
		Callable(subject, "perform"),
		object,
		Callable(object, "perform"),
		null,
		Callable(),
		Callable(validator, "validate")
	)

	var result: Dictionary = action.do()
	assert_bool(result["success"]).is_false()
	assert_str(result["reason"]).is_equal(Action.REASON_OUT_OF_RANGE)
	assert_int(validator.calls).is_equal(1)
	assert_int(subject.calls).is_equal(0)
	assert_int(object.calls).is_equal(0)


func test_do_returns_false_when_subject_or_object_is_missing() -> void:
	var subject: ActionActor = ActionActor.new("subject")
	var object: ActionActor = ActionActor.new("object")
	var action: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT,
		null,
		Callable(subject, "perform"),
		object,
		Callable(object, "perform"),
		null,
		Callable()
	)

	var result: Dictionary = action.do()
	assert_bool(result["success"]).is_false()
	assert_that(result["objects"]).is_empty()
	assert_int(subject.calls).is_equal(0)
	assert_int(object.calls).is_equal(0)


func test_equals_compares_hand_and_callables() -> void:
	var subject: ActionActor = ActionActor.new("subject")
	var object: ActionActor = ActionActor.new("object")
	var subject_verb: Callable = Callable(subject, "perform")
	var object_verb: Callable = Callable(object, "perform")
	var first: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT, subject, subject_verb, object, object_verb, null, Callable()
	)
	var same: Action = Action.new(
		MarbleCharacter.INTERACT.RIGHT, subject, subject_verb, object, object_verb, null, Callable()
	)
	var other_hand: Action = Action.new(
		MarbleCharacter.INTERACT.LEFT, subject, subject_verb, object, object_verb, null, Callable()
	)

	assert_bool(first.equals(same)).is_true()
	assert_bool(first.equals(other_hand)).is_false()


func test_failure_results_classify_temporary_and_invalid_reasons() -> void:
	var temporary: Dictionary = Action.make_result(false, [], Action.REASON_OUT_OF_RANGE)
	var invalid: Dictionary = Action.make_result(false, [], Action.REASON_SUBJECT_UNAVAILABLE)

	assert_str(temporary["failure_type"]).is_equal(Action.FAILURE_TYPE_TEMPORARY)
	assert_str(invalid["failure_type"]).is_equal(Action.FAILURE_TYPE_INVALID)
	assert_str(Action.get_failure_message(Action.REASON_OUT_OF_RANGE)).contains("Move closer")
	assert_str(Action.get_failure_message(Action.REASON_SUBJECT_UNAVAILABLE)).is_equal(
		"Required item unavailable."
	)