class_name EntityRegistry
extends RefCounted

const DEFINITION_DIRECTORY: String = "res://src/entity/defs"

static var _definitions: Array[EntityDef] = []
static var _definitions_by_id: Dictionary = {}
static var _definitions_by_chat_name: Dictionary = {}


static func get_definitions() -> Array[EntityDef]:
	if _definitions.is_empty():
		var definition_files: PackedStringArray = ResourceLoader.list_directory(DEFINITION_DIRECTORY)
		definition_files.sort()
		for file_name: String in definition_files:
			if not file_name.ends_with(".tres"):
				continue
			var definition: EntityDef = load("%s/%s" % [DEFINITION_DIRECTORY, file_name]) as EntityDef
			if definition:
				_definitions.append(definition)
		_definitions.sort_custom(func(a: EntityDef, b: EntityDef) -> bool: return a.id < b.id)
		for definition: EntityDef in _definitions:
			_definitions_by_id[definition.id] = definition
			for chat_name: StringName in definition.chat_names:
				_definitions_by_chat_name[chat_name] = definition
	return _definitions


static func get_definition(entity_id: StringName) -> EntityDef:
	get_definitions()
	return _definitions_by_id.get(entity_id) as EntityDef


static func get_definition_by_chat_name(chat_name: StringName) -> EntityDef:
	get_definitions()
	return _definitions_by_chat_name.get(chat_name) as EntityDef


static func get_chat_names() -> Array[String]:
	var names: Array[String] = []
	for definition: EntityDef in get_definitions():
		for chat_name: StringName in definition.chat_names:
			names.append(String(chat_name))
	names.sort()
	return names