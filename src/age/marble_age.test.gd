class_name MarbleAgeTest
extends GdUnitTestSuite


var instance: MarbleAge


func before_test() -> void:
	instance = auto_free(MarbleAge.new())


func test_age_zero_is_first_day_of_first_month() -> void:
	assert_int(instance.get_month()).is_equal(0)
	assert_int(instance.get_day_of_month()).is_equal(1)
	assert_int(instance.get_day_of_week()).is_equal(0)
	assert_int(instance.get_week_of_month()).is_equal(0)


func test_day_rolls_over_at_midnight() -> void:
	instance.age = MarbleAge.SECONDS_IN_DAY - 1
	assert_int(instance.get_day_of_month()).is_equal(1)

	instance.age = MarbleAge.SECONDS_IN_DAY
	assert_int(instance.get_day_of_month()).is_equal(2)
	assert_int(instance.get_day_of_week()).is_equal(1)


func test_week_rolls_over_after_seven_days() -> void:
	instance.age = 6 * MarbleAge.SECONDS_IN_DAY
	assert_int(instance.get_day_of_week()).is_equal(6)
	assert_int(instance.get_week_of_month()).is_equal(0)

	instance.age = 7 * MarbleAge.SECONDS_IN_DAY
	assert_int(instance.get_day_of_week()).is_equal(0)
	assert_int(instance.get_week_of_month()).is_equal(1)


func test_month_rolls_over_after_twenty_eight_days() -> void:
	instance.age = MarbleAge.SECONDS_IN_MONTH - 1
	assert_int(instance.get_month()).is_equal(0)
	assert_int(instance.get_day_of_month()).is_equal(28)
	assert_int(instance.get_week_of_month()).is_equal(3)

	instance.age = MarbleAge.SECONDS_IN_MONTH
	assert_int(instance.get_month()).is_equal(1)
	assert_int(instance.get_day_of_month()).is_equal(1)
	assert_int(instance.get_day_of_week()).is_equal(0)
	assert_int(instance.get_week_of_month()).is_equal(0)


func test_month_wraps_at_end_of_year() -> void:
	instance.age = MarbleAge.SECONDS_IN_YEAR - 1
	assert_int(instance.get_month()).is_equal(MarbleAge.MONTHS_IN_YEAR - 1)

	instance.age = MarbleAge.SECONDS_IN_YEAR
	assert_int(instance.get_month()).is_equal(0)
	assert_int(instance.get_day_of_month()).is_equal(1)