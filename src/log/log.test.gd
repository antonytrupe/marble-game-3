class_name MarbleLogTest
extends GdUnitTestSuite


func test_load_pre_ready_restores_log_scale() -> void:
	var instance: MarbleLog = auto_free(MarbleLog.new())
	instance.load_pre_ready({"log_scale": 0.35})

	assert_float(instance.log_scale).is_equal_approx(0.35, 0.0001)