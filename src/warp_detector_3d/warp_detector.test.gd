class_name WarpDetectorTest
extends GdUnitTestSuite


func test_body_events_leave_warp_monument_collection_unchanged() -> void:
	var detector: WarpDetector = auto_free(WarpDetector.new())
	var body: Node3D = auto_free(Node3D.new())

	detector._on_body_entered(body)
	detector._on_body_exited(body)

	assert_that(detector.warp_monuments).is_empty()