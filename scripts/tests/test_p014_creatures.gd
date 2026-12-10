extends RefCounted

const CATALOG_DIRECTORY: String = "res://resources/catalog"


func run_suite(asserts: TestAsserts) -> void:
	asserts.set_current_test("P014: official Creature definitions")
	var catalog: CardCatalog = CardCatalog.new()
	if not asserts.assert_true(catalog.load_and_validate(CATALOG_DIRECTORY), str(catalog.get_diagnostics())):
		return
	asserts.assert_true(catalog.get_diagnostics().is_empty(), "Production catalog has no diagnostics")

	_check_card(asserts, catalog, &"human_recruit", "Realm Recruit", CardDefinition.Tribe.HUMAN, 1, Vector3i(2, 2, 0), 0)
	var guard: CardDefinition = _check_card(asserts, catalog, &"human_guard", "Rampart Guard", CardDefinition.Tribe.HUMAN, 2, Vector3i(1, 5, 1), 0)
	var knight: CardDefinition = _check_card(asserts, catalog, &"human_knight", "Oathbound Knight", CardDefinition.Tribe.HUMAN, 4, Vector3i(4, 5, 0), 1)
	_check_card(asserts, catalog, &"elf_archer", "Sylvan Archer", CardDefinition.Tribe.ELF, 2, Vector3i(3, 2, 0), 0)
	var healer: CardDefinition = _check_card(asserts, catalog, &"elf_healer", "Woodland Healer", CardDefinition.Tribe.ELF, 3, Vector3i(1, 4, 0), 1)
	if guard != null:
		asserts.assert_equal(guard.get_meta(&"base_armor_status", &""), &"CONFIG", "Rampart Guard Armor remains configurable")
	if knight != null and knight.abilities.size() == 1:
		_check_knight(asserts, knight.abilities[0])
	if healer != null and healer.abilities.size() == 1:
		_check_healer(asserts, healer.abilities[0])


func _check_card(
	asserts: TestAsserts, catalog: CardCatalog, id: StringName, display_name: String,
	tribe: CardDefinition.Tribe, mana: int, stats: Vector3i, ability_count: int
) -> CardDefinition:
	asserts.set_current_test("P014: " + id)
	var card: CardDefinition = catalog.get_definition(id)
	if not asserts.assert_true(card != null, "Find official definition by ID"):
		return null
	asserts.assert_equal(card.definition_id, id, "Definition ID")
	asserts.assert_equal(card.display_name, display_name, "Display name")
	asserts.assert_equal(card.card_type, CardDefinition.CardType.CREATURE, "Card category")
	asserts.assert_equal(card.tribe, tribe, "Tribe")
	asserts.assert_equal(card.mana_cost, mana, "Printed mana cost")
	asserts.assert_equal(Vector3i(card.base_attack, card.base_max_hp, card.base_armor), stats, "Attack / max HP / Armor")
	asserts.assert_equal(card.allowed_slots, [CardDefinition.SlotType.WEAPON, CardDefinition.SlotType.PROTECTION], "One Weapon and one Protection slot")
	asserts.assert_equal(card.target_spec, null, "No card-level effect target")
	asserts.assert_equal(card.abilities.size(), ability_count, "Official ability count")
	return card


func _check_knight(asserts: TestAsserts, ability: AbilityDefinition) -> void:
	asserts.set_current_test("P014: Oathbound Knight passive")
	asserts.assert_equal(ability.get_meta(&"status", &""), &"PROPOSAL", "Ability status")
	asserts.assert_equal(ability.mode, AbilityDefinition.AbilityMode.PASSIVE, "Passive mode")
	asserts.assert_equal(ability.activation_cost, null, "No activation cost")
	asserts.assert_equal(ability.trigger_event, AbilityDefinition.TriggerEvent.NONE, "No trigger")
	if asserts.assert_true(ability.condition != null, "Row predicate exists"):
		asserts.assert_equal(ability.condition.required_row, ConditionSpec.Row.ATTACK, "Attack row only")
	if not asserts.assert_equal(ability.operations.size(), 1, "One stat modifier"):
		return
	var effect: EffectOperation = ability.operations[0]
	_check_target(asserts, effect.effective_target(ability.target_spec), TargetSpec.Selection.SELF, TargetSpec.Relation.ANY)
	asserts.assert_equal(effect.op_code, EffectOperation.OpCode.MODIFY_STAT, "Stat modifier")
	asserts.assert_equal(effect.stat_type, EffectOperation.StatType.ATK, "Attack stat")
	asserts.assert_equal(effect.int_value, 1, "+1 Attack")
	if asserts.assert_true(effect.duration != null, "Conditional duration exists"):
		asserts.assert_equal(effect.duration.kind, DurationSpec.Kind.WHILE_CONDITION_MET, "Bonus lasts while the row predicate holds")


func _check_healer(asserts: TestAsserts, ability: AbilityDefinition) -> void:
	asserts.set_current_test("P014: Woodland Healer activation")
	asserts.assert_equal(ability.get_meta(&"status", &""), &"CONFIG", "Ability status")
	asserts.assert_equal(ability.mode, AbilityDefinition.AbilityMode.ACTIVE, "Active mode")
	asserts.assert_equal(ability.trigger_event, AbilityDefinition.TriggerEvent.NONE, "No trigger")
	asserts.assert_equal(ability.condition, null, "No row predicate")
	if asserts.assert_true(ability.activation_cost != null, "Activation cost exists"):
		asserts.assert_equal(ability.activation_cost.mana, 1, "Costs one mana")
		asserts.assert_equal(ability.activation_cost.charges, 0, "No charge cost")
		asserts.assert_false(ability.activation_cost.tap, "No tap cost")
	if not asserts.assert_equal(ability.operations.size(), 1, "One healing operation"):
		return
	var effect: EffectOperation = ability.operations[0]
	_check_target(asserts, effect.effective_target(ability.target_spec), TargetSpec.Selection.CHOSEN, TargetSpec.Relation.ALLIED)
	asserts.assert_equal(effect.op_code, EffectOperation.OpCode.HEAL, "Heal operation")
	asserts.assert_equal(effect.int_value, 2, "Restore 2 HP")
	asserts.assert_equal(effect.duration, null, "Instantaneous heal")


func _check_target(
	asserts: TestAsserts, target: TargetSpec, selection: TargetSpec.Selection, relation: TargetSpec.Relation
) -> void:
	if not asserts.assert_true(target != null, "Effective target exists"):
		return
	asserts.assert_equal(target.kind, TargetSpec.Kind.CREATURE, "Target a Creature")
	asserts.assert_equal(target.selection, selection, "Target selection")
	asserts.assert_equal(target.relation, relation, "Target relation")
	asserts.assert_equal(target.count, 1, "One target")
	asserts.assert_equal(target.row, TargetSpec.Row.ANY, "No target row restriction")
	asserts.assert_equal(target.column, 0, "No target column restriction")
