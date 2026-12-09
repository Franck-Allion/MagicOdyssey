class_name CardCatalog
extends RefCounted
## A failed load preserves the last fully validated catalog.

class Diagnostic extends RefCounted:
	var file_path: String
	var definition_id: StringName
	var field_path: String
	var reason: String

	func _init(path: String, id: StringName, field: String, message: String) -> void:
		file_path = path
		definition_id = id
		field_path = field
		reason = message

	func _to_string() -> String:
		var identity: String = " [%s]" % definition_id if not definition_id.is_empty() else ""
		return "%s%s %s: %s" % [file_path, identity, field_path, reason]


## Godot may log a failed property assignment and still return a Resource.
class LoadErrors extends Logger:
	var reason: String = ""
	var _thread_id: int = OS.get_thread_caller_id()

	func _log_error(
		_function: String, _file: String, _line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]
	) -> void:
		if OS.get_thread_caller_id() == _thread_id and error_type != Logger.ERROR_TYPE_WARNING and reason.is_empty():
			reason = rationale if not rationale.is_empty() else code


var _definitions: Dictionary[StringName, CardDefinition] = {}
var _diagnostics: Array[Diagnostic] = []


func load_and_validate(directory: String) -> bool:
	var diagnostics: Array[Diagnostic] = []
	var paths: PackedStringArray = []
	if directory.strip_edges().is_empty():
		diagnostics.append(Diagnostic.new(directory, &"", "directory", "Catalog directory is required."))
	else:
		_discover(directory.simplify_path(), paths, diagnostics)
	if paths.is_empty() and diagnostics.is_empty():
		diagnostics.append(Diagnostic.new(directory, &"", "directory", "No catalog .tres resources found."))
	paths.sort()

	var candidates: Dictionary[StringName, CardDefinition] = {}
	var sources: Dictionary[StringName, String] = {}
	for path: String in paths:
		var definition: CardDefinition = _load_definition(path, diagnostics)
		if definition == null:
			continue
		var id: StringName = definition.definition_id
		for message: String in definition.validate():
			var separator: int = message.find(": ")
			diagnostics.append(Diagnostic.new(path, id, message.left(separator), message.substr(separator + 2)))
		if id.is_empty():
			continue
		if sources.has(id):
			diagnostics.append(Diagnostic.new(path, id, "definition_id", "Duplicate ID. First declared in %s." % sources[id]))
			continue
		sources[id] = path
		candidates[id] = definition

	for id: StringName in candidates:
		_validate_references(candidates[id], sources[id], candidates, diagnostics)
	_diagnostics = diagnostics
	if not diagnostics.is_empty():
		return false
	_definitions = candidates
	return true


## Callers receive an independent printed definition, including nested resources.
func get_definition(definition_id: StringName) -> CardDefinition:
	var definition: CardDefinition = _definitions.get(definition_id)
	if definition == null:
		return null
	return definition.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as CardDefinition


## Returns IDs in sorted resource-path order.
func get_definition_ids() -> Array[StringName]:
	return _definitions.keys()


func get_diagnostics() -> Array[Diagnostic]:
	return _diagnostics.duplicate()


func _discover(directory: String, paths: PackedStringArray, diagnostics: Array[Diagnostic]) -> void:
	var access: DirAccess = DirAccess.open(directory)
	if access == null:
		diagnostics.append(Diagnostic.new(directory, &"", "directory", "Cannot open catalog directory (%s)." % error_string(DirAccess.get_open_error())))
		return
	var entries: PackedStringArray = ResourceLoader.list_directory(directory)
	entries.sort()
	for entry: String in entries:
		if entry.ends_with("/"):
			var name: String = entry.trim_suffix("/")
			if not access.is_link(name):
				_discover(directory.path_join(name), paths, diagnostics)
		elif entry.get_extension().to_lower() == "tres":
			paths.append(directory.path_join(entry))


func _load_definition(path: String, diagnostics: Array[Diagnostic]) -> CardDefinition:
	var load_errors: LoadErrors = LoadErrors.new()
	OS.add_logger(load_errors)
	var resource: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	OS.remove_logger(load_errors)
	var definition: CardDefinition = resource as CardDefinition
	if not load_errors.reason.is_empty():
		var id: StringName = definition.definition_id if definition != null else &""
		diagnostics.append(Diagnostic.new(path, id, "resource", load_errors.reason))
		return null
	if resource == null:
		diagnostics.append(Diagnostic.new(path, &"", "resource", "Resource could not be loaded. Check its syntax and dependencies."))
	elif definition == null:
		diagnostics.append(Diagnostic.new(path, &"", "resource", "Expected CardDefinition, found %s." % resource.get_class()))
	return definition


func _validate_references(
	definition: CardDefinition, path: String, candidates: Dictionary[StringName, CardDefinition],
	diagnostics: Array[Diagnostic]
) -> void:
	for ability_index: int in definition.abilities.size():
		var ability: AbilityDefinition = definition.abilities[ability_index]
		if ability == null:
			continue
		for operation_index: int in ability.operations.size():
			var operation: EffectOperation = ability.operations[operation_index]
			if operation == null or operation.op_code != EffectOperation.OpCode.SUMMON:
				continue
			var target_id: StringName = operation.summon_definition_id
			if target_id.is_empty():
				continue
			var target: CardDefinition = candidates.get(target_id)
			var field: String = "abilities[%d].operations[%d].summon_definition_id" % [ability_index, operation_index]
			if target == null:
				diagnostics.append(Diagnostic.new(path, definition.definition_id, field, "Unknown definition ID '%s'." % target_id))
			elif target.card_type != CardDefinition.CardType.CREATURE:
				diagnostics.append(Diagnostic.new(path, definition.definition_id, field, "SUMMON requires a Creature, but '%s' is %s." % [
					target_id, CardDefinition.CardType.find_key(target.card_type),
				]))
