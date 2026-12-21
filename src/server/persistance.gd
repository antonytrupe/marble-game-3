extends Node

const ENTITY_TABLE: String = "entities"
const SNAPSHOT_INTERVAL: float = 30.0
const SERIALIZER: Script = preload("res://src/server/persistence_serializer.gd")

signal persist(entity: Variant)
signal delete(entity_key: String)
signal load_game
signal load_started
signal load_finished
signal new_game
signal load_object(name: String, data: Dictionary)
signal entity_persisted(entity_key: String, data: Dictionary)

var _db: SQLite
var _dirty_entities: Dictionary = {}
var _dirty_deletes: Dictionary = {}
var _snapshot_elapsed: float = 0.0
var _is_flushing: bool = false


func _ready() -> void:
	persist.connect(_mark_dirty, CONNECT_DEFERRED)
	delete.connect(_delete, CONNECT_DEFERRED)
	load_game.connect(_load_game)
	new_game.connect(_new_game)


func _process(delta: float) -> void:
	_snapshot_elapsed += delta
	if _snapshot_elapsed >= SNAPSHOT_INTERVAL:
		_snapshot_elapsed = 0.0
		snapshot()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		snapshot()


func _mark_dirty(entity: Variant) -> void:
	if typeof(entity) != TYPE_OBJECT or not is_instance_valid(entity):
		return
	if not (entity is Node):
		return
	var node: Node = entity as Node
	if not node.has_method("get_data"):
		return
	var entity_key: String = _get_node_entity_key(node)
	if entity_key.is_empty():
		return
	_dirty_deletes.erase(entity_key)
	_dirty_entities[entity_key] = weakref(node)


func _delete(entity_key: String) -> void:
	if entity_key.is_empty() or not entity_key.begins_with("/"):
		return
	_dirty_entities.erase(entity_key)
	_dirty_deletes[entity_key] = true


func get_entity_key_for(entity: Node) -> String:
	if not is_instance_valid(entity):
		return ""
	return _get_node_entity_key(entity)


func _get_node_entity_key(node: Node) -> String:
	var parent: Node = node.get_parent()
	if not parent:
		return ""
	return SERIALIZER.get_entity_key({"name": str(node.name), "parent": str(parent.get_path())})


func _init_db() -> bool:
	if _db == null:
		_db = SQLite.new()
		_db.path = "user://server.db"
		if not _db.open_db():
			_db = null
			return false
	if not _db.query(
			"CREATE TABLE IF NOT EXISTS %s (entity_key TEXT PRIMARY KEY NOT NULL, data TEXT NOT NULL);" % ENTITY_TABLE
	):
		return false
	return _migrate_legacy_tables()


func _migrate_legacy_tables() -> bool:
	if not _db.query("PRAGMA user_version;"):
		return false
	var version_rows: Array = _db.query_result.duplicate(true)
	var schema_version: int = 0
	if not version_rows.is_empty():
		schema_version = int(version_rows[0].get("user_version", 0))
	if schema_version >= SERIALIZER.CURRENT_VERSION:
		return true

	if not _db.query("BEGIN TRANSACTION;"):
		return false
	var success: bool = _copy_legacy_tables()
	if success:
		success = _db.query("PRAGMA user_version = %d;" % SERIALIZER.CURRENT_VERSION)
	if success:
		success = _db.query("COMMIT;")
	if not success:
		_db.query("ROLLBACK;")
	return success


func _copy_legacy_tables() -> bool:
	if not _db.query(
			"SELECT name FROM sqlite_schema WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name;"
	):
		return false
	var table_rows: Array = _db.query_result.duplicate(true)
	for table_row: Dictionary in table_rows:
		var table_name: String = str(table_row.get("name", ""))
		if table_name.is_empty() or table_name == ENTITY_TABLE or not table_name.is_valid_identifier():
			continue
		if not _db.query("PRAGMA table_info(\"%s\");" % table_name):
			return false
		var column_rows: Array = _db.query_result.duplicate(true)
		var has_name: bool = false
		var has_data: bool = false
		for column_row: Dictionary in column_rows:
			var column_name: String = str(column_row.get("name", ""))
			has_name = has_name or column_name == "name"
			has_data = has_data or column_name == "data"
		if not has_name or not has_data:
			continue
		if not _db.query("SELECT name, data FROM \"%s\";" % table_name):
			return false
		var legacy_rows: Array = _db.query_result.duplicate(true)
		for legacy_row: Dictionary in legacy_rows:
			var serialized: Variant = legacy_row.get("data", "")
			if typeof(serialized) != TYPE_STRING:
				continue
			var legacy_data: Variant = JSON.parse_string(serialized)
			if typeof(legacy_data) != TYPE_DICTIONARY:
				continue
			var data: Dictionary = legacy_data.duplicate(true)
			if not data.has("name"):
				data["name"] = str(legacy_row.get("name", ""))
			var entity_key: String = SERIALIZER.get_entity_key(data)
			var versioned_data: String = SERIALIZER.encode_data(data)
			if entity_key.is_empty() or versioned_data.is_empty():
				continue
			if not _db.query_with_bindings(
					"INSERT INTO %s (entity_key, data) VALUES (?, ?) ON CONFLICT(entity_key) DO NOTHING;" % ENTITY_TABLE,
					[entity_key, versioned_data]
			):
				return false
	return true


func _load_game() -> void:
	_load_all_entities()


func _new_game() -> void:
	if not _init_db() or not _db.query("BEGIN TRANSACTION;"):
		return
	var cleared: bool = _db.query("DELETE FROM %s;" % ENTITY_TABLE)
	if cleared:
		cleared = _db.query("COMMIT;")
	if not cleared:
		_db.query("ROLLBACK;")
		return
	_dirty_entities.clear()
	_dirty_deletes.clear()
	_load_all_entities()


func _load_all_entities() -> void:
	load_started.emit()
	if not _init_db():
		load_finished.emit()
		return
	var rows: Array = _db.select_rows(ENTITY_TABLE, "", ["entity_key", "data"])
	for row: Dictionary in rows:
		var data: Dictionary = SERIALIZER.decode_data(str(row.get("data", "")))
		if data.is_empty():
			continue
		var entity_key: String = SERIALIZER.get_entity_key(data)
		if entity_key != str(row.get("entity_key", "")):
			continue
		load_object.emit(str(data.get("name", "")), data)
	load_finished.emit()


func _persist(entity: Variant) -> void:
	_mark_dirty(entity)


func _prepare_write(entity_key: String) -> Dictionary:
	var reference: WeakRef = _dirty_entities.get(entity_key) as WeakRef
	if not reference:
		return {}
	var node: Node = reference.get_ref() as Node
	if not node or not is_instance_valid(node) or not node.has_method("get_data"):
		return {}
	var raw_data: Variant = node.call("get_data")
	if typeof(raw_data) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = raw_data
	if SERIALIZER.get_entity_key(data) != entity_key or entity_key != _get_node_entity_key(node):
		return {}
	var serialized: String = SERIALIZER.encode_data(data)
	if serialized.is_empty():
		return {}
	return {"entity_key": entity_key, "data": serialized}


func _flush_dirty() -> bool:
	if _is_flushing:
		return false
	if _dirty_entities.is_empty() and _dirty_deletes.is_empty():
		return true
	if not _init_db():
		return false

	var writes: Array[Dictionary] = []
	var invalid_keys: Array[String] = []
	for entity_key: String in _dirty_entities.keys().duplicate():
		var write: Dictionary = _prepare_write(entity_key)
		if write.is_empty():
			invalid_keys.append(entity_key)
		else:
			writes.append(write)
	for entity_key: String in invalid_keys:
		_dirty_entities.erase(entity_key)

	var deletes: Array[String] = []
	for entity_key: Variant in _dirty_deletes.keys():
		deletes.append(str(entity_key))
	if writes.is_empty() and deletes.is_empty():
		return true

	_is_flushing = true
	var success: bool = _db.query("BEGIN IMMEDIATE TRANSACTION;")
	if success:
		for entity_key: String in deletes:
			if not _db.query_with_bindings(
					"DELETE FROM %s WHERE entity_key = ?;" % ENTITY_TABLE,
					[entity_key]
			):
				success = false
				break
	if success:
		for write: Dictionary in writes:
			if not _db.query_with_bindings(
					"INSERT INTO %s (entity_key, data) VALUES (?, ?) ON CONFLICT(entity_key) DO UPDATE SET data=excluded.data;" % ENTITY_TABLE,
					[write.entity_key, write.data]
			):
				success = false
				break
	if success:
		success = _db.query("COMMIT;")
	if not success:
		_db.query("ROLLBACK;")
	else:
		for write: Dictionary in writes:
			_dirty_entities.erase(write.entity_key)
			entity_persisted.emit(write.entity_key, SERIALIZER.decode_data(write.data))
		for entity_key: String in deletes:
			_dirty_deletes.erase(entity_key)
	_is_flushing = false
	return success


func snapshot() -> bool:
	if not _init_db():
		return false
	for entity: Node in get_tree().get_nodes_in_group("persist"):
		_mark_dirty(entity)
	return _flush_dirty()
