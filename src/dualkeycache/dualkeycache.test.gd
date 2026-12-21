class_name DualKeyCacheTest
extends GdUnitTestSuite


func test_pairs_are_order_independent() -> void:
	var cache: DualKeyCache = DualKeyCache.new()
	cache.insert(10, 20, 1.5)

	assert_bool(cache.has(20, 10)).is_true()
	assert_float(cache.get_value(20, 10)).is_equal(1.5)


func test_invalidation_removes_only_entries_using_changed_piece() -> void:
	var cache: DualKeyCache = DualKeyCache.new()
	cache.insert(10, 20, "first")
	cache.insert(20, 30, "second")

	cache.invalidate_by_single_piece(10)

	assert_int(cache.size()).is_equal(1)
	assert_bool(cache.has(10, 20)).is_false()
	assert_bool(cache.has(20, 30)).is_true()

	cache.invalidate_by_single_piece(20)
	assert_int(cache.size()).is_equal(0)
	assert_bool(cache._dependency_index.is_empty()).is_true()


func test_self_pair_is_registered_and_invalidated_once() -> void:
	var cache: DualKeyCache = DualKeyCache.new()
	cache.insert(10, 10, "self")

	cache.invalidate_by_single_piece(10)

	assert_int(cache.size()).is_equal(0)
	assert_bool(cache._dependency_index.is_empty()).is_true()


func test_update_by_single_piece_keeps_entry_until_invalidated() -> void:
	var cache: DualKeyCache = DualKeyCache.new()
	cache.insert(10, 20, "before")
	cache.invalidate_or_update_by_single_piece(10, "after")

	assert_that(cache.get_value(20, 10)).is_equal("after")
	cache.invalidate_by_single_piece(20)
	assert_int(cache.size()).is_equal(0)