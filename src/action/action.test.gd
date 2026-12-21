class_name ActionTest
extends GdUnitTestSuite


class ActionActor extends RefCounted:
	var name: String
	var result: bool
	var calls: int = 0

	func _init(actor_name: String, action_result: bool = true) -> void:
		name = actor_name
		result = action_result

	func perform(_hand: MarbleCharacter.INTERACT, _objects: Array) -> bool:
		calls += 1
		return result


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

	assert_bool(action.do()).is_true()
	assert_int(subject.calls).is_equal(1)
	assert_int(object.calls).is_equal(1)
	assert_int(indirect_object.calls).is_equal(1)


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

	assert_bool(action.do()).is_false()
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