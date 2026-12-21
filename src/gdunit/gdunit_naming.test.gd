class_name GdunitNamingTest
extends GdUnitTestSuite


func test_dot_test_file_name_uses_canonical_suite_name() -> void:
	var test_case := GdUnitTestCase.from(
		"res://src/server/tree_spawn.test.gd",
		"res://src/server/tree_spawn.test.gd",
		0,
		"test_spawn")

	assert_that(test_case.suite_name).is_equal("tree_spawn_test")
	assert_that(test_case.fully_qualified_name).is_equal("src.server.tree_spawn_test.test_spawn")


func test_suite_path_uses_project_file_suffix() -> void:
	var path := GdUnitTestSuiteScanner.resolve_test_suite_path("res://src/server/tree_spawn.gd", "src")

	assert_that(path).is_equal("res://src/server/tree_spawn.test.gd")