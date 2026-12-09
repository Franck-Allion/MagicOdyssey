extends RefCounted

const CREATURE: String = "res://resources/fixtures/p011/creature.tres"
const EQUIPMENT: String = "res://resources/fixtures/p011/equipment.tres"
const ABILITIES: String = "res://resources/fixtures/p012/creature_abilities.tres"

var _root: String
var _files: PackedStringArray = []
var _directories: PackedStringArray = []


func run_suite(asserts: TestAsserts) -> void:
	_root = "user://p013_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_create_directory(asserts, _root)
	_test_catalog_and_reload(asserts)
	_test_external_dependency_reload(asserts)
	_test_bad_resources(asserts)
	_test_invalid_fields(asserts)
	_test_missing_or_wrong_reference(asserts)
	_test_slot_numbers(asserts)
	for path: String in _files:
		DirAccess.remove_absolute(path)
	_directories.reverse()
	for directory: String in _directories:
		DirAccess.remove_absolute(directory)


func _test_catalog_and_reload(asserts: TestAsserts) -> void:
	asserts.set_current_test("P013: discovery, forward references and atomic reload")
	var directory: String = _root.path_join("valid")
	var nested: String = directory.path_join("units")
	_create_directory(asserts, directory)
	_create_directory(asserts, nested)
	var creature: CardDefinition = _fixture(CREATURE)
	var creature_path: String = nested.path_join("z_unit.tres")
	_save(asserts, creature_path, creature)
	_save(asserts, directory.path_join("b_gear.tres"), _fixture(EQUIPMENT))
	_save(asserts, directory.path_join("a_cast.tres"), _summon_spell(creature.definition_id))
	_write_text(asserts, directory.path_join("notes.txt"), "A file outside the catalog format.")

	var catalog: CardCatalog = CardCatalog.new()
	var expected: Array[StringName] = [&"fixture_summon", &"fixture_equipment", &"fixture_creature"]
	asserts.assert_true(catalog.load_and_validate(directory), str(catalog.get_diagnostics()))
	asserts.assert_equal(catalog.get_definition_ids(), expected, "Order is resource path, including a forward reference")
	asserts.assert_true(catalog.get_diagnostics().is_empty(), "Valid catalog clears diagnostics")
	asserts.assert_equal(catalog.get_definition(&"absent_id"), null, "Unknown ID lookup")
	var gear: CardDefinition = catalog.get_definition(&"fixture_equipment")
	if asserts.assert_true(gear != null, "Lookup Equipment by stable ID"):
		asserts.assert_equal(gear.card_type, CardDefinition.CardType.EQUIPMENT, "Typed lookup")
		gear.definition_id = &"tampered"
		gear.abilities[0].operations[0].int_value = 999
		var current: CardDefinition = catalog.get_definition(&"fixture_equipment")
		asserts.assert_equal(current.definition_id, &"fixture_equipment", "Lookup cannot change published identity")
		asserts.assert_equal(current.abilities[0].operations[0].int_value, 2, "Lookup cannot mutate nested printed state")

	var extra: CardDefinition = _fixture(CREATURE)
	extra.definition_id = &"z_addition"
	_save(asserts, directory.path_join("c_new.tres"), extra)
	asserts.assert_true(catalog.load_and_validate(directory), "Additional card needs no loader change")
	expected.insert(2, &"z_addition")
	asserts.assert_equal(catalog.get_definition_ids(), expected, "Reload indexes new card in path order")
	asserts.assert_true(catalog.load_and_validate(directory), "Repeat same discovery")
	asserts.assert_equal(catalog.get_definition_ids(), expected, "Repeatable order")

	creature.display_name = "Revised Guard"
	_save(asserts, creature_path, creature)
	extra.mana_cost = -1
	_save(asserts, directory.path_join("c_new.tres"), extra)
	asserts.assert_false(catalog.load_and_validate(directory), "Reject a malformed reload")
	asserts.assert_equal(catalog.get_definition_ids(), expected, "Failed reload preserves published keys")
	var retained: CardDefinition = catalog.get_definition(creature.definition_id)
	if asserts.assert_true(retained != null, "Retain prior creature"):
		asserts.assert_not_equal(retained.display_name, creature.display_name, "Failed source changes do not leak")
	extra.mana_cost = 3
	_save(asserts, directory.path_join("c_new.tres"), extra)
	asserts.assert_true(catalog.load_and_validate(directory), "Corrected reload succeeds")
	var reloaded: CardDefinition = catalog.get_definition(creature.definition_id)
	if asserts.assert_true(reloaded != null, "Reloaded creature is available"):
		asserts.assert_equal(reloaded.display_name, creature.display_name, "Load current data without stale cache")
	asserts.assert_true(catalog.get_diagnostics().is_empty(), "Successful reload resets diagnostics")


func _test_external_dependency_reload(asserts: TestAsserts) -> void:
	asserts.set_current_test("P013: external resources and cache isolation")
	var directory: String = _root.path_join("external_catalog")
	_create_directory(asserts, directory)
	var cost_path: String = _root.path_join("activation_cost.tres")
	var cost: CostSpec = CostSpec.new()
	cost.mana = 1
	_save(asserts, cost_path, cost)
	var cached_cost: CostSpec = ResourceLoader.load(cost_path) as CostSpec
	if not asserts.assert_true(cached_cost != null, "Load and retain normal cached dependency"):
		return
	var card: CardDefinition = _fixture(ABILITIES)
	card.abilities[0].activation_cost = cached_cost
	var card_path: String = directory.path_join("unit.tres")
	_save(asserts, card_path, card)
	var catalog: CardCatalog = CardCatalog.new()
	asserts.assert_true(catalog.load_and_validate(directory), "Load an external subresource")
	cost.mana = -1
	_save(asserts, cost_path, cost)
	asserts.assert_false(catalog.load_and_validate(directory), "Read changed dependency instead of reusing cache")
	_expect_issue(asserts, catalog, card_path, card.definition_id, "abilities[0].activation_cost.mana", "nonnegative")
	asserts.assert_equal(cached_cost.mana, 1, "Reload does not mutate Godot's cached resource")
	var published: CardDefinition = catalog.get_definition(card.definition_id)
	if asserts.assert_true(published != null, "Keep prior catalog after invalid dependency edit"):
		asserts.assert_equal(published.abilities[0].activation_cost.mana, 1, "Keep prior nested data")


func _test_bad_resources(asserts: TestAsserts) -> void:
	asserts.set_current_test("P013: duplicate identity and resource IO")
	var directory: String = _root.path_join("bad")
	_create_directory(asserts, directory)
	var catalog: CardCatalog = CardCatalog.new()
	var missing: String = directory.path_join("absent")
	asserts.assert_false(catalog.load_and_validate(missing), "Missing directory")
	_expect_issue(asserts, catalog, missing, &"", "directory", "Cannot open")
	asserts.assert_false(catalog.load_and_validate(directory), "Empty directory")
	_expect_issue(asserts, catalog, directory, &"", "directory", "No catalog")
	var creature: CardDefinition = _fixture(CREATURE)
	var first: String = directory.path_join("a_valid.tres")
	var duplicate: String = directory.path_join("b_duplicate.tres")
	var unreadable: String = directory.path_join("c_unreadable.tres")
	var wrong_type: String = directory.path_join("d_wrong_type.tres")
	var missing_dependency: String = directory.path_join("e_missing_dependency.tres")
	var invalid_array: String = directory.path_join("f_invalid_array.tres")
	var creature_text: String = FileAccess.get_file_as_string(CREATURE)
	_save(asserts, duplicate, creature)
	_save(asserts, first, creature)
	_write_text(asserts, unreadable, '[gd_resource type="Resource" format=3]\n[resource]\n broken = [')
	_save(asserts, wrong_type, Gradient.new())
	_write_text(asserts, missing_dependency, creature_text.replace("card_definition.gd", "p013_missing.gd"))
	_write_text(asserts, invalid_array, creature_text.replace("Array[int]([0, 1])", 'Array[String](["weapon"])'))
	asserts.assert_false(catalog.load_and_validate(directory), "Reject all invalid catalog entries")
	asserts.assert_true(catalog.get_definition_ids().is_empty(), "Initial rejection publishes no definitions")
	_expect_issue(asserts, catalog, duplicate, creature.definition_id, "definition_id", first)
	_expect_issue(asserts, catalog, unreadable, &"", "resource", "Parse Error")
	_expect_issue(asserts, catalog, wrong_type, &"", "resource", "Expected CardDefinition")
	_expect_issue(asserts, catalog, missing_dependency, &"", "resource", "p013_missing.gd")
	_expect_issue(asserts, catalog, invalid_array, creature.definition_id, "resource", "Cannot assign")


func _test_invalid_fields(asserts: TestAsserts) -> void:
	asserts.set_current_test("P013: nested field paths")
	var directory: String = _root.path_join("schema")
	_create_directory(asserts, directory)
	var card: CardDefinition = _fixture(ABILITIES)
	card.mana_cost = -1
	card.display_name = ""
	card.allowed_slots = [99 as CardDefinition.SlotType]
	var ability: AbilityDefinition = card.abilities[0]
	ability.activation_cost.mana = -1
	ability.target_spec.column = 99
	ability.operations[0].op_code = 99 as EffectOperation.OpCode
	ability.operations.append(null)
	var equip: EffectOperation = EffectOperation.new()
	equip.op_code = EffectOperation.OpCode.EQUIP
	equip.equipment_slot = 99 as EffectOperation.EquipmentSlot
	ability.operations.append(equip)
	card.abilities[1].operations[0].duration.kind = 99 as DurationSpec.Kind
	card.abilities[1].condition.required_row = 99 as ConditionSpec.Row
	card.abilities.append(null)
	var issue_path: String = directory.path_join("nested.tres")
	_save(asserts, issue_path, card)

	var missing_id: CardDefinition = _fixture(CREATURE)
	missing_id.definition_id = &""
	var missing_id_path: String = directory.path_join("no_id.tres")
	_save(asserts, missing_id_path, missing_id)
	var catalog: CardCatalog = CardCatalog.new()
	asserts.assert_false(catalog.load_and_validate(directory), "L1-B32: malformed typed resources prevent catalog startup")
	asserts.assert_equal(catalog.get_definition(card.definition_id), null, "Invalid resource is never published")
	_expect_issue(asserts, catalog, missing_id_path, &"", "definition_id", "nonempty")
	_expect_issue(asserts, catalog, issue_path, card.definition_id, "display_name", "Required")
	_expect_issue(asserts, catalog, issue_path, card.definition_id, "mana_cost", "between 0 and 20")
	_expect_issue(asserts, catalog, issue_path, card.definition_id, "allowed_slots[0]", "Weapon or Protection")
	_expect_issue(asserts, catalog, issue_path, card.definition_id, "abilities[0].activation_cost.mana", "nonnegative")
	_expect_issue(asserts, catalog, issue_path, card.definition_id, "abilities[0].target_spec.column", "between 0 and 6")
	_expect_issue(asserts, catalog, issue_path, card.definition_id, "abilities[0].operations[0].op_code", "opcode")
	_expect_issue(asserts, catalog, issue_path, card.definition_id, "abilities[0].operations[1]", "Required")
	_expect_issue(asserts, catalog, issue_path, card.definition_id, "abilities[0].operations[2].equipment_slot", "Weapon or Protection")
	_expect_issue(asserts, catalog, issue_path, card.definition_id, "abilities[1].operations[0].duration.kind", "defined")
	_expect_issue(asserts, catalog, issue_path, card.definition_id, "abilities[1].condition.required_row", "ATTACK or DEFENSE")
	_expect_issue(asserts, catalog, issue_path, card.definition_id, "abilities[3]", "Required")


func _test_missing_or_wrong_reference(asserts: TestAsserts) -> void:
	asserts.set_current_test("P013: cross-definition category checks")
	var directory: String = _root.path_join("references")
	_create_directory(asserts, directory)
	var path: String = directory.path_join("a_cast.tres")
	var reference_path: String = "abilities[0].operations[0].summon_definition_id"
	var spell: CardDefinition = _summon_spell(&"fixture_equipment")
	_save(asserts, path, spell)
	var catalog: CardCatalog = CardCatalog.new()
	asserts.assert_false(catalog.load_and_validate(directory), "Reject missing SUMMON definition")
	_expect_issue(asserts, catalog, path, spell.definition_id, reference_path, "Unknown definition ID")
	_save(asserts, directory.path_join("b_gear.tres"), _fixture(EQUIPMENT))
	asserts.assert_false(catalog.load_and_validate(directory), "Reject a non-Creature SUMMON definition")
	_expect_issue(asserts, catalog, path, spell.definition_id, reference_path, "requires a Creature")


func _test_slot_numbers(asserts: TestAsserts) -> void:
	asserts.set_current_test("P013: serialized slot compatibility")
	asserts.assert_equal(int(CardDefinition.SlotType.WEAPON), 0, "Printed Weapon ordinal")
	asserts.assert_equal(int(CardDefinition.SlotType.PROTECTION), 1, "Printed Protection ordinal")
	asserts.assert_equal(int(EffectOperation.EquipmentSlot.WEAPON), int(CardDefinition.SlotType.WEAPON), "Weapon semantics align")
	asserts.assert_equal(int(EffectOperation.EquipmentSlot.PROTECTION), int(CardDefinition.SlotType.PROTECTION), "Protection semantics align")
	asserts.assert_false(CardDefinition.SlotType.values().has(int(EffectOperation.EquipmentSlot.NONE)), "Unset operation slot is never Creature capacity")


func _expect_issue(
	asserts: TestAsserts, catalog: CardCatalog, path: String, id: StringName, field: String, reason: String
) -> void:
	var diagnostics: Array[CardCatalog.Diagnostic] = catalog.get_diagnostics()
	for issue: CardCatalog.Diagnostic in diagnostics:
		if issue.file_path == path and issue.definition_id == id and issue.field_path == field and issue.reason.contains(reason):
			asserts.assert_true(true, str(issue))
			return
	asserts.assert_true(false, "Expected %s [%s] %s containing '%s'. Got %s" % [path, id, field, reason, diagnostics])


func _create_directory(asserts: TestAsserts, path: String) -> void:
	_directories.append(path)
	asserts.assert_equal(DirAccess.make_dir_absolute(path), OK, "Create test directory " + path)


func _save(asserts: TestAsserts, path: String, resource: Resource) -> void:
	if not _files.has(path):
		_files.append(path)
	asserts.assert_equal(ResourceSaver.save(resource, path), OK, "Save test fixture " + path)


func _write_text(asserts: TestAsserts, path: String, content: String) -> void:
	_files.append(path)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if asserts.assert_true(file != null, "Create test file " + path):
		file.store_string(content)
		file.close()


func _fixture(path: String) -> CardDefinition:
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardDefinition


func _summon_spell(target_id: StringName) -> CardDefinition:
	var spell: CardDefinition = CardDefinition.new()
	spell.definition_id = &"fixture_summon"
	spell.display_name = "Fixture Summon"
	spell.card_type = CardDefinition.CardType.SPELL
	spell.target_spec = TargetSpec.new()
	spell.target_spec.kind = TargetSpec.Kind.EMPTY_SLOT
	spell.target_spec.relation = TargetSpec.Relation.ALLIED
	var ability: AbilityDefinition = AbilityDefinition.new()
	ability.mode = AbilityDefinition.AbilityMode.ACTIVE
	var operation: EffectOperation = EffectOperation.new()
	operation.op_code = EffectOperation.OpCode.SUMMON
	operation.summon_definition_id = target_id
	ability.operations.append(operation)
	spell.abilities.append(ability)
	return spell
