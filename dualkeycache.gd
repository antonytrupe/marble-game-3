class_name DualKeyCache

var _cache: Dictionary[String, Variant] = {}
var _dependency_index: Dictionary[int, Array] = {}
var _key_pieces: Dictionary[String, Array] = {}


func has(piece_1: int, piece_2: int) -> bool:
	return _cache.has(_get_key(piece_1, piece_2))


func get_value(piece_1: int, piece_2: int, default_value: Variant = null) -> Variant:
	return _cache.get(_get_key(piece_1, piece_2), default_value)


func size() -> int:
	return _cache.size()


func insert(piece_1: int, piece_2: int, value: Variant) -> void:
	var key: String = _get_key(piece_1, piece_2)
	_cache[key] = value
	var pieces: Array[int] = [piece_1]
	if piece_2 != piece_1:
		pieces.append(piece_2)
	_key_pieces[key] = pieces
	_register_dependency(piece_1, key)
	if piece_2 != piece_1:
		_register_dependency(piece_2, key)


func invalidate_by_single_piece(changed_piece: int) -> void:
	invalidate_or_update_by_single_piece(changed_piece)


func invalidate_or_update_by_single_piece(changed_piece: int, new_value: Variant = null) -> void:
	if not _dependency_index.has(changed_piece):
		return

	var affected_keys: Array = _dependency_index[changed_piece].duplicate()
	for key: String in affected_keys:
		if new_value == null:
			_remove_entry(key)
		else:
			_cache[key] = new_value


func clear() -> void:
	_cache.clear()
	_dependency_index.clear()
	_key_pieces.clear()


func _get_key(piece_1: int, piece_2: int) -> String:
	return "%d:%d" % [mini(piece_1, piece_2), maxi(piece_1, piece_2)]


func _register_dependency(piece: int, key: String) -> void:
	if not _dependency_index.has(piece):
		_dependency_index[piece] = [] as Array[String]

	if not _dependency_index[piece].has(key):
		_dependency_index[piece].append(key)


func _remove_entry(key: String) -> void:
	_cache.erase(key)
	if not _key_pieces.has(key):
		return

	for piece: int in _key_pieces[key]:
		_unregister_dependency(piece, key)
	_key_pieces.erase(key)


func _unregister_dependency(piece: int, key: String) -> void:
	if not _dependency_index.has(piece):
		return

	_dependency_index[piece].erase(key)
	if _dependency_index[piece].is_empty():
		_dependency_index.erase(piece)
