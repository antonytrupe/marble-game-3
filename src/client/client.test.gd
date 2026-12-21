# GdUnit generated TestSuite
class_name ClientTest
extends GdUnitTestSuite

@warning_ignore('unused_parameter')
@warning_ignore('return_value_discarded')

var client: Client
var first_character: MarbleCharacter
var second_character: MarbleCharacter


func before_test() -> void:
	client = auto_free(Client.new())
	first_character = auto_free(MarbleCharacter.get_scene().instantiate())
	first_character.name = "FirstCharacter"
	add_child(first_character)
	second_character = auto_free(MarbleCharacter.get_scene().instantiate())
	second_character.name = "SecondCharacter"
	add_child(second_character)


func test_camera_state_is_saved_and_restored_per_character() -> void:
	var settings: ConfigFile = client._client_settings
	client.set_client_setting("general", "language", "en")
	var first_pivot: Transform3D = Transform3D(Basis.from_euler(Vector3(0.4, 0.7, 0.0)), Vector3(1, 2, 3))
	var first_camera: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.5, 0.25, 4))
	var second_pivot: Transform3D = Transform3D(Basis.from_euler(Vector3(-0.2, 0.1, 0.0)), Vector3(4, 5, 6))
	var second_camera: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, 0, 6))
	first_character.camera_pivot.transform = first_pivot
	first_character.camera.transform = first_camera
	second_character.camera_pivot.transform = second_pivot
	second_character.camera.transform = second_camera

	client._store_camera_state(settings, first_character)
	client._store_camera_state(settings, second_character)
	first_character.camera_pivot.transform = Transform3D.IDENTITY
	first_character.camera.transform = Transform3D.IDENTITY
	second_character.camera_pivot.transform = Transform3D.IDENTITY
	second_character.camera.transform = Transform3D.IDENTITY

	client._restore_camera_state(settings, first_character)
	client._restore_camera_state(settings, second_character)

	assert_that(first_character.camera_pivot.transform).is_equal(first_pivot)
	assert_that(first_character.camera.transform).is_equal(first_camera)
	assert_that(second_character.camera_pivot.transform).is_equal(second_pivot)
	assert_that(second_character.camera.transform).is_equal(second_camera)
	assert_str(client.get_client_setting("general", "language")).is_equal("en")


func test_legacy_camera_settings_migrate_without_overwriting_current_settings() -> void:
	var settings: ConfigFile = ConfigFile.new()
	var legacy_settings: ConfigFile = ConfigFile.new()
	var expected_pivot: Transform3D = Transform3D(Basis.from_euler(Vector3(0.4, 0.7, 0.0)), Vector3(1, 2, 3))
	var expected_camera: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.5, 0.25, 4))
	settings.set_value("general", "language", "en")
	settings.set_value("camera.FirstCharacter", "camera_transform", Transform3D.IDENTITY)
	legacy_settings.set_value("FirstCharacter", "camera_pivot_transform", expected_pivot)
	legacy_settings.set_value("FirstCharacter", "camera_transform", expected_camera)

	var migrated: bool = client._migrate_legacy_camera_settings(settings, legacy_settings)
	client._restore_camera_state(settings, first_character)

	assert_that(migrated).is_true()
	assert_that(first_character.camera_pivot.transform).is_equal(expected_pivot)
	assert_that(first_character.camera.transform).is_equal(Transform3D.IDENTITY)
	assert_str(settings.get_value("general", "language")).is_equal("en")


func test_queue_settings_save_stores_camera_state_and_starts_timer() -> void:
	var timer: Timer = auto_free(Timer.new())
	add_child(timer)
	client._settings_save_timer = timer
	client.current_character = first_character
	var expected_pivot: Transform3D = Transform3D(Basis.from_euler(Vector3(0.2, 0.4, 0.0)), Vector3(1, 2, 3))
	var expected_camera: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.5, 0.25, 4))
	first_character.camera_pivot.transform = expected_pivot
	first_character.camera.transform = expected_camera

	client._queue_settings_save()

	assert_bool(client._settings_dirty).is_true()
	assert_bool(timer.is_stopped()).is_false()
	assert_that(client.get_client_setting("camera.FirstCharacter", "camera_pivot_transform")).is_equal(expected_pivot)
	assert_that(client.get_client_setting("camera.FirstCharacter", "camera_transform")).is_equal(expected_camera)


func test_queue_settings_save_does_nothing_without_current_character() -> void:
	client._queue_settings_save()

	assert_bool(client._settings_dirty).is_false()


func test_restore_camera_state_ignores_invalid_transform_values() -> void:
	var settings: ConfigFile = ConfigFile.new()
	var original_pivot: Transform3D = first_character.camera_pivot.transform
	var expected_camera: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.5, 0.25, 4))
	settings.set_value("camera.FirstCharacter", "camera_pivot_transform", Vector3.ONE)
	settings.set_value("camera.FirstCharacter", "camera_transform", expected_camera)

	client._restore_camera_state(settings, first_character)

	assert_that(first_character.camera_pivot.transform).is_equal(original_pivot)
	assert_that(first_character.camera.transform).is_equal(expected_camera)