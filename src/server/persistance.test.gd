class_name PersistanceTest
extends GdUnitTestSuite

const PERSISTANCE_SCRIPT: Script = preload("res://src/server/persistance.gd")
const SERIALIZER: Script = preload("res://src/server/persistence_serializer.gd")

var persistance: Node
var db: SQLite


func before_test() -> void:
	persistance = PERSISTANCE_SCRIPT.new()
	add_child(persistance)
	db = SQLite.new()
	db.path = ":memory:"
	assert_bool(db.open_db()).is_true()
	persistance.set("_db", db)
	assert_bool(persistance.call("_init_db")).is_true()


func after_test() -> void:
	db.close_db()
	persistance.free()


func test_ready_connects_lifecycle_signals() -> void:
	assert_bool(persistance.is_connected("load_game", Callable(persistance, "_load_game"))).is_true()
	assert_bool(persistance.is_connected("new_game", Callable(persistance, "_new_game"))).is_true()
	assert_bool(persistance.is_connected("delete", Callable(persistance, "_delete"))).is_true()
	assert_bool(persistance.is_connected("persist", Callable(persistance, "_mark_dirty"))).is_true()


func test_persist_signal_tracks_duplicate_entities_as_dirty_before_writing() -> void:
	var acorn: Acorn = auto_free(Acorn.get_scene().instantiate())
	add_child(acorn)
	acorn.name = "DirtyAcorn"

	persistance.emit_signal("persist", acorn)
	persistance.emit_signal("persist", acorn)
	await get_tree().process_frame

	assert_int(persistance.get("_dirty_entities").size()).is_equal(1)
	assert_that(db.select_rows("entities", "", ["entity_key", "data"])).is_empty()
	assert_bool(persistance.call("_flush_dirty")).is_true()
	assert_int(db.select_rows("entities", "", ["entity_key", "data"]).size()).is_equal(1)


func test_persist_uses_versioned_data_in_the_shared_entity_table() -> void:
	var acorn: Acorn = auto_free(Acorn.get_scene().instantiate())
	add_child(acorn)
	acorn.name = "VersionedAcorn"
	persistance.call("_persist", acorn)
	assert_bool(persistance.call("_flush_dirty")).is_true()

	var rows: Array = db.select_rows("entities", "", ["entity_key", "data"])
	assert_int(rows.size()).is_equal(1)
	assert_int(int(JSON.parse_string(rows[0].data).version)).is_equal(1)
	assert_str(rows[0].entity_key).is_equal("%s/VersionedAcorn" % get_path())


func test_player_persistence_emits_confirmation_after_commit() -> void:
	var player: Player = auto_free(Player.get_scene().instantiate())
	add_child(player)
	player.name = "PersistedClient"
	player.has_persistent_identity = true
	var persisted_entities: Array[Dictionary] = []
	persistance.entity_persisted.connect(
		func(entity_key: String, data: Dictionary) -> void:
			persisted_entities.append({"entity_key": entity_key, "data": data})
	)

	persistance.call("_persist", player)

	assert_bool(persistance.call("_flush_dirty")).is_true()
	assert_int(persisted_entities.size()).is_equal(1)
	assert_str(persisted_entities[0].entity_key).is_equal("%s/PersistedClient" % get_path())
	assert_str(persisted_entities[0].data.scene_file_path).is_equal("res://src/player/player.tscn")
	assert_int(db.select_rows("entities", "", ["entity_key"]).size()).is_equal(1)


func test_snapshot_persists_latest_state_and_coalesces_dirty_signals() -> void:
	var acorn: Acorn = auto_free(Acorn.get_scene().instantiate())
	add_child(acorn)
	acorn.name = "SnapshotAcorn"
	acorn.transform.origin = Vector3(1, 2, 3)
	persistance.emit_signal("persist", acorn)
	acorn.transform.origin = Vector3(4, 5, 6)

	assert_bool(persistance.call("snapshot")).is_true()
	var rows: Array = db.select_rows("entities", "", ["data"])
	var record: Dictionary = JSON.parse_string(rows[0].data)
	assert_str(record.data.transform).is_equal(var_to_str(acorn.transform))


func test_snapshot_serializes_acorn_and_fence_entities() -> void:
	var acorn: Acorn = auto_free(Acorn.get_scene().instantiate())
	var fence: Fence = auto_free(Fence.SCENE.instantiate())
	add_child(acorn)
	add_child(fence)
	acorn.name = "SavedAcorn"
	fence.name = "SavedFence"

	assert_bool(persistance.call("snapshot")).is_true()
	assert_int(db.select_rows("entities", "", ["entity_key"]).size()).is_equal(2)


func test_malformed_persist_signal_is_ignored() -> void:
	persistance.emit_signal("persist", "not an entity")
	await get_tree().process_frame
	assert_that(persistance.get("_dirty_entities")).is_empty()
	assert_that(db.select_rows("entities", "", ["entity_key"])).is_empty()


func test_serializer_rejects_unsupported_and_unknown_data_versions() -> void:
	var malformed: Dictionary = {
		"name": "Malformed",
		"parent": "/root/Game/World/Items",
		"scene_file_path": "res://src/log/log.tscn",
		"unsupported": auto_free(Node.new()),
	}
	var flat_data: Dictionary = {
		"name": "OldLog",
		"parent": "/root/Game/World/Items",
		"scene_file_path": "res://src/log/log.tscn",
		"transform": var_to_str(Transform3D.IDENTITY),
	}
	assert_str(SERIALIZER.encode_data(malformed)).is_empty()
	assert_that(SERIALIZER.decode_data('{"version":99,"data":{}}')).is_empty()
	assert_that(SERIALIZER.decode_data(JSON.stringify(flat_data))).is_empty()


func test_load_all_entities_emits_each_stored_object() -> void:
	var acorn: Acorn = auto_free(Acorn.get_scene().instantiate())
	add_child(acorn)
	acorn.name = "LoadedAcorn"
	acorn.transform.origin = Vector3(1, 2, 3)
	persistance.call("_persist", acorn)
	persistance.call("_flush_dirty")
	var loaded: Array[Dictionary] = []
	persistance.connect("load_object", func(object_name: String, data: Dictionary) -> void: loaded.append({"name": object_name, "data": data}))

	persistance.call("_load_all_entities")

	assert_int(loaded.size()).is_equal(1)
	assert_str(loaded[0].name).is_equal("LoadedAcorn")
	assert_str(loaded[0].data.transform).is_equal(var_to_str(acorn.transform))
	assert_bool(loaded[0].data.has("schema_version")).is_false()


func test_delete_signal_removes_saved_object() -> void:
	var acorn: Acorn = auto_free(Acorn.get_scene().instantiate())
	add_child(acorn)
	acorn.name = "DeletedAcorn"
	persistance.call("_persist", acorn)
	persistance.call("_flush_dirty")
	persistance.emit_signal("delete", persistance.call("get_entity_key_for", acorn))
	await get_tree().process_frame
	persistance.call("_flush_dirty")

	assert_that(db.select_rows("entities", "", ["entity_key"])).is_empty()


func test_load_game_refreshes_tables_loads_objects_and_emits_finished() -> void:
	var acorn: Acorn = auto_free(Acorn.get_scene().instantiate())
	add_child(acorn)
	acorn.name = "LoadGameAcorn"
	persistance.call("_persist", acorn)
	persistance.call("_flush_dirty")
	var loaded_names: Array[String] = []
	var finished: Array[bool] = []
	persistance.connect("load_object", func(object_name: String, _data: Dictionary) -> void: loaded_names.append(object_name))
	persistance.connect("load_finished", func() -> void: finished.append(true))

	persistance.emit_signal("load_game")

	assert_that(loaded_names).is_equal(["LoadGameAcorn"])
	assert_that(finished).has_size(1)


func test_new_game_clears_saved_entities_and_emits_finished() -> void:
	var acorn: Acorn = auto_free(Acorn.get_scene().instantiate())
	add_child(acorn)
	acorn.name = "ExistingAcorn"
	persistance.call("_persist", acorn)
	persistance.call("_flush_dirty")
	var finished: Array[bool] = []
	persistance.connect("load_finished", func() -> void: finished.append(true))

	persistance.emit_signal("new_game")

	assert_that(db.select_rows("entities", "", ["entity_key"])).is_empty()
	assert_that(finished).has_size(1)


func test_legacy_table_is_not_imported_into_the_current_entity_table() -> void:
	assert_bool(db.query("CREATE TABLE LegacyLog (name TEXT PRIMARY KEY, data TEXT NOT NULL);")).is_true()
	assert_bool(db.query_with_bindings(
			"INSERT INTO LegacyLog (name, data) VALUES (?, ?);",
			[
				"OldLog",
				JSON.stringify({
					"name": "OldLog",
					"parent": "/root/Game/World/Items",
					"scene_file_path": "res://src/log/log.tscn",
					"transform": var_to_str(Transform3D.IDENTITY),
				})
			]
	)).is_true()
	assert_bool(db.query("PRAGMA user_version = 0;")).is_true()
	assert_bool(persistance.call("_init_db")).is_true()

	var rows: Array = db.select_rows("entities", "", ["entity_key", "data"])
	assert_that(rows).is_empty()