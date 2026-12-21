class_name MarbleItemTest
extends GdUnitTestSuite


var instance: MarbleItem


func before_test() -> void:
	instance = mock("res://src/inventory/marble_item.tscn", CALL_REAL_FUNC)
	add_child(instance)


func test_process_advances_age_by_warped_delta_on_server() -> void:
	do_return(true).on(instance).is_server()
	instance.warp_speed = 2.5
	instance._process(4.0)

	assert_float(instance.age.age).is_equal(10.0)


func test_process_does_not_advance_age_on_client() -> void:
	do_return(false).on(instance).is_server()
	instance.warp_speed = 2.5
	instance._process(4.0)

	assert_float(instance.age.age).is_equal(0.0)