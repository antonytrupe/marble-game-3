extends RefCounted

const CURRENT_VERSION: int = 1


static func encode_data(value: Variant) -> String:
	if typeof(value) != TYPE_DICTIONARY:
		return ""
	var data: Dictionary = value.duplicate(true)
	data.erase("schema_version")
	if not _is_valid_payload(data):
		return ""
	var normalized: Dictionary = _normalize_value(data) as Dictionary
	return JSON.stringify({"version": CURRENT_VERSION, "data": normalized})


static func decode_data(serialized: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(serialized)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary
	if parsed.has("version") or parsed.has("data"):
		var version: Variant = parsed.get("version")
		if typeof(version) not in [TYPE_INT, TYPE_FLOAT] or version != CURRENT_VERSION:
			return {}
		if typeof(parsed.get("data")) != TYPE_DICTIONARY:
			return {}
		data = parsed.data.duplicate(true)
	else:
		# Existing saves contain a flat dictionary and are treated as schema version 0.
		data = parsed.duplicate(true)
	if not _is_valid_payload(data):
		return {}
	var normalized: Dictionary = _normalize_value(data) as Dictionary
	normalized["schema_version"] = CURRENT_VERSION
	return normalized


static func get_entity_key(data: Dictionary) -> String:
	var name: Variant = data.get("name")
	var parent: Variant = data.get("parent")
	if typeof(name) not in [TYPE_STRING, TYPE_STRING_NAME] or str(name).is_empty():
		return ""
	if typeof(parent) != TYPE_STRING or parent.is_empty():
		return ""
	return "%s/%s" % [parent.trim_suffix("/"), str(name)]


static func _is_valid_payload(data: Dictionary) -> bool:
	var name: Variant = data.get("name")
	var parent: Variant = data.get("parent")
	var scene_file_path: Variant = data.get("scene_file_path")
	if typeof(name) not in [TYPE_STRING, TYPE_STRING_NAME] or str(name).is_empty():
		return false
	if typeof(parent) != TYPE_STRING or parent.is_empty():
		return false
	if typeof(scene_file_path) != TYPE_STRING or scene_file_path.is_empty():
		return false
	if not _is_json_compatible(data):
		return false
	if data.has("transform"):
		if typeof(data.transform) != TYPE_STRING:
			return false
		if typeof(str_to_var(data.transform)) != TYPE_TRANSFORM3D:
			return false
	return true


static func _is_json_compatible(value: Variant) -> bool:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING, TYPE_STRING_NAME:
			return true
		TYPE_FLOAT:
			return is_finite(value)
		TYPE_ARRAY:
			for item: Variant in value:
				if not _is_json_compatible(item):
					return false
			return true
		TYPE_DICTIONARY:
			for key: Variant in value:
				if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME] or not _is_json_compatible(value[key]):
					return false
			return true
	return false


static func _normalize_value(value: Variant) -> Variant:
	match typeof(value):
		TYPE_STRING_NAME:
			return str(value)
		TYPE_ARRAY:
			var normalized: Array = []
			for item: Variant in value:
				normalized.append(_normalize_value(item))
			return normalized
		TYPE_DICTIONARY:
			var normalized: Dictionary = {}
			for key: Variant in value:
				normalized[str(key)] = _normalize_value(value[key])
			return normalized
	return value