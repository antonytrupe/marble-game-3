class_name PersistanceTest
extends GdUnitTestSuite

const PERSISTANCE_SCRIPT: Script = preload("res://src/server/persistance.gd")

var persistance: Node
var db: SQLite


func before_test() -> void:
	persistance = PERSISTANCE_SCRIPT.new()
	add_child(persistance)
	db = SQLite.new()
	db.path = ":memory:"
	assert_bool(db.open_db()).is_true()
	persistance.set("_db", db)


func after_test() -> void:
	db.close_db()


func test_ready_connects_lifecycle_signals() -> void:
	assert_bool(persistance.is_connected("load_game", Callable(persistance, "_load_game"))).is_true()
	assert_bool(persistance.is_connected("new_game", Callable(persistance, "_new_game"))).is_true()
	assert_bool(persistance.is_connected("delete", Callable(persistance, "_delete"))).is_true()


func test_persist_creates_table_and_upserts_serialized_data() -> void:
	var log: MarbleLog = auto_free(MarbleLog.new())
	log.name = "SavedLog"
	log.log_scale = 0.35
	persistance.call("_persist", log)
	log.log_scale = 0.7
	persistance.call("_persist", log)

	var rows: Array = db.select_rows("MarbleLog", "", ["name", "data"])
	assert_that(persistance.get("tables")).is_equal(["MarbleLog"])
	assert_int(rows.size()).is_equal(1)
	assert_str(rows[0].name).is_equal("SavedLog")
	assert_float(JSON.parse_string(rows[0].data).log_scale).is_equal_approx(0.7, 0.0001)


func test_create_table_does_not_duplicate_existing_table() -> void:
	persistance.call("_persist", auto_free(MarbleLog.new()))
	persistance.call("_create_table", "MarbleLog")

	assert_that(persistance.get("tables")).is_equal(["MarbleLog"])


func test_load_all_entities_emits_each_stored_object() -> void:
	var log: MarbleLog = auto_free(MarbleLog.new())
	log.name = "LoadedLog"
	log.log_scale = 0.45
	persistance.call("_persist", log)
	var loaded: Array[Dictionary] = []
	persistance.connect("load_object", func(object_name: String, data: Dictionary) -> void: loaded.append({"name": object_name, "data": data}))

	persistance.call("_load_all_entities")

	assert_int(loaded.size()).is_equal(1)
	assert_str(loaded[0].name).is_equal("LoadedLog")
	assert_float(loaded[0].data.log_scale).is_equal_approx(0.45, 0.0001)


func test_delete_signal_removes_saved_object() -> void:
	var log: MarbleLog = auto_free(MarbleLog.new())
	log.name = "DeletedLog"
	persistance.call("_persist", log)
	persistance.emit_signal("delete", log)

	assert_that(db.select_rows("MarbleLog", "", ["name"])).is_empty()


func test_load_game_refreshes_tables_loads_objects_and_emits_finished() -> void:
	var log: MarbleLog = auto_free(MarbleLog.new())
	log.name = "LoadGameLog"
	persistance.call("_persist", log)
	var loaded_names: Array[String] = []
	var finished: Array[bool] = []
	persistance.connect("load_object", func(object_name: String, _data: Dictionary) -> void: loaded_names.append(object_name))
	persistance.connect("load_finished", func() -> void: finished.append(true))

	persistance.emit_signal("load_game")

	assert_that(loaded_names).is_equal(["LoadGameLog"])
	assert_that(finished).has_size(1)
	assert_bool(persistance.is_connected("persist", Callable(persistance, "_persist"))).is_true()


func test_new_game_drops_existing_tables_and_emits_finished() -> void:
	var log: MarbleLog = auto_free(MarbleLog.new())
	log.name = "ExistingLog"
	persistance.call("_persist", log)
	var finished: Array[bool] = []
	persistance.connect("load_finished", func() -> void: finished.append(true))

	persistance.emit_signal("new_game")

	assert_that(persistance.get("tables")).is_empty()
	assert_that(db.select_rows("sqlite_schema", "type='table' and name='MarbleLog'", ["name"])).is_empty()
	assert_that(finished).has_size(1)