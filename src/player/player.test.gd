class_name PlayerTest
extends GdUnitTestSuite


func test_get_data_includes_player_and_character_state() -> void:
	var player: Player = auto_free(Player.new())
	player.name = "Steam_12"
	player.has_persistent_identity = true
	player.characters = ["character_a", "character_b"]
	player.current_character_id = "character_b"

	var data: Dictionary = player.get_data()
	assert_str(data.name).is_equal("Steam_12")
	assert_that(data.characters).is_equal(["character_a", "character_b"])
	assert_str(data.current_character_id).is_equal("character_b")
	assert_str(data.parent).is_empty()


func test_load_pre_ready_restores_available_fields() -> void:
	var player: Player = auto_free(Player.new())
	player.load_pre_ready({"characters": ["character_a"], "current_character_id": "character_a"})

	assert_that(player.characters).is_equal(["character_a"])
	assert_str(player.current_character_id).is_equal("character_a")


func test_load_pre_ready_leaves_missing_fields_unchanged() -> void:
	var player: Player = auto_free(Player.new())
	player.characters = ["existing"]
	player.current_character_id = "existing"
	player.load_pre_ready({})

	assert_that(player.characters).is_equal(["existing"])
	assert_str(player.current_character_id).is_equal("existing")