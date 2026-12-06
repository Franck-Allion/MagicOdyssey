extends RefCounted

const DAMAGE: String = "res://resources/fixtures/p011/spell.tres"
const EQUIPMENT: String = "res://resources/fixtures/p011/equipment.tres"
const FIXTURES: String = "res://resources/fixtures/p012/"


func run_suite(asserts: TestAsserts) -> void:
	_test_fixtures(asserts)
	_test_structure(asserts)
	_test_operations(asserts)
	_test_card_context(asserts)
	_test_round_trip(asserts)


func _test_fixtures(asserts: TestAsserts) -> void:
	asserts.set_current_test("P012: declarative fixtures")
	var paths: Array[String] = [
		DAMAGE, FIXTURES + "heal_spell.tres", FIXTURES + "shield_spell.tres", FIXTURES + "blessing_spell.tres",
	]
	var amounts: Array[int] = [4, 3, 3, 2]
	for index: int in paths.size():
		var spell: CardDefinition = _load_card(paths[index])
		if not asserts.assert_true(spell != null, paths[index]):
			continue
		asserts.assert_equal(spell.validate(), PackedStringArray(), "Spell fixture validates")
		var operation: EffectOperation = spell.abilities[0].operations[0]
		asserts.assert_equal(operation.op_code, index, "Opcode")
		asserts.assert_equal(operation.int_value, amounts[index], "Amount")
		asserts.assert_equal(spell.target_spec.kind, TargetSpec.Kind.CREATURE, "Creature target")
		asserts.assert_equal(spell.target_spec.count, 1, "Single target")
		asserts.assert_equal(spell.target_spec.relation, TargetSpec.Relation.ENEMY if index == 0 else TargetSpec.Relation.ALLIED, "Side")
		if index < 2:
			asserts.assert_equal(operation.duration, null, "Instantaneous effect")
		else:
			asserts.assert_equal(operation.duration.kind, index - 2, "Shield is permanent and blessing ends at turn end")
		if index == 3:
			asserts.assert_equal(operation.stat_type, EffectOperation.StatType.ATK, "Blessing modifies Attack")
	var creature: CardDefinition = _load_card(FIXTURES + "creature_abilities.tres")
	if asserts.assert_true(creature != null, "Load Creature ability fixtures"):
		asserts.assert_equal(creature.validate(), PackedStringArray(), "Creature ability fixtures validate")
		asserts.assert_equal(creature.abilities[0].activation_cost.mana, 1, "Paid active ability")
		asserts.assert_equal(creature.abilities[1].condition.required_row, ConditionSpec.Row.ATTACK, "Conditional passive")
		asserts.assert_equal(creature.abilities[2].trigger_event, AbilityDefinition.TriggerEvent.ON_SUMMON, "Summon trigger")
		asserts.assert_equal(creature.abilities[2].target_spec.selection, TargetSpec.Selection.SELF, "Trigger targets source")
	var equipment: CardDefinition = _load_card(EQUIPMENT)
	if asserts.assert_true(equipment != null, "Load Equipment fixture"):
		asserts.assert_equal(equipment.validate(), PackedStringArray(), "Equipment fixture validates")
		asserts.assert_equal(equipment.abilities[0].target_spec.selection, TargetSpec.Selection.BEARER, "Modifier follows bearer")
		asserts.assert_equal(equipment.abilities[0].operations[0].duration.kind, DurationSpec.Kind.WHILE_EQUIPPED, "Equipment lifetime")


func _test_structure(asserts: TestAsserts) -> void:
	asserts.set_current_test("P012: target, cost, duration and ability validation")
	var target: TargetSpec = TargetSpec.new()
	target.count = 2
	target.row = TargetSpec.Row.DEFENSE
	target.column = 6
	asserts.assert_true(target.validate().is_empty(), "Chosen multi-target with board constraints")
	target.kind = TargetSpec.Kind.HERO
	target.count = 0
	target.column = 7
	asserts.assert_equal(target.validate().size(), 3, "Reject zero targets and impossible coordinates")
	target.kind = 99 as TargetSpec.Kind
	asserts.assert_equal(target.validate().size(), 4, "Unknown target enum")
	target = TargetSpec.new()
	target.selection = TargetSpec.Selection.SELF
	target.relation = TargetSpec.Relation.ENEMY
	asserts.assert_equal(target.validate().size(), 1, "SELF cannot be filtered as an enemy")
	var cost: CostSpec = CostSpec.new()
	cost.tap = true
	cost.mana = 1
	cost.charges = 2
	asserts.assert_true(cost.validate().is_empty(), "Independent typed cost components compose")
	cost.mana = -1
	cost.charges = -2
	asserts.assert_equal(cost.validate().size(), 2, "Reject negative costs")
	var duration: DurationSpec = DurationSpec.new()
	for kind: DurationSpec.Kind in DurationSpec.Kind.values():
		duration.kind = kind
		asserts.assert_true(duration.validate().is_empty(), "Defined lifetime %s" % kind)
	duration.kind = 99 as DurationSpec.Kind
	asserts.assert_equal(duration.validate().size(), 1, "Unknown duration enum")
	var ability: AbilityDefinition = AbilityDefinition.new()
	ability.mode = AbilityDefinition.AbilityMode.TRIGGERED
	ability.activation_cost = cost
	asserts.assert_equal(ability.validate().size(), 5, "Automatic abilities reject costs and require a trigger and effects")
	ability.mode = 99 as AbilityDefinition.AbilityMode
	ability.trigger_event = 99 as AbilityDefinition.TriggerEvent
	ability.activation_cost = null
	ability.operations = [null]
	ability.condition = ConditionSpec.new()
	ability.condition.required_row = 99 as ConditionSpec.Row
	asserts.assert_equal(ability.validate().size(), 4, "Invalid mode, event, condition and null operation")


func _test_operations(asserts: TestAsserts) -> void:
	asserts.set_current_test("P012: operation payloads")
	var operation: EffectOperation = EffectOperation.new()
	asserts.assert_equal(operation.validate().size(), 2, "Damage requires target and amount")
	operation.int_value = 4
	var invalid_fallback: TargetSpec = TargetSpec.new()
	invalid_fallback.relation = 99 as TargetSpec.Relation
	asserts.assert_equal(operation.validate(invalid_fallback).size(), 1, "Validate inherited target constraints")
	operation.target_spec = TargetSpec.new()
	operation.duration = DurationSpec.new()
	operation.stat_type = EffectOperation.StatType.ARMOR
	asserts.assert_equal(operation.validate().size(), 2, "Damage rejects duration and stat")
	operation.op_code = EffectOperation.OpCode.ADD_SHIELD
	operation.stat_type = EffectOperation.StatType.NONE
	operation.duration.kind = DurationSpec.Kind.UNTIL_NEXT_TURN_START
	asserts.assert_true(operation.validate().is_empty(), "A shield can expire at a later turn start")
	operation.duration = null
	asserts.assert_equal(operation.validate().size(), 1, "Shield needs an explicit lifetime")

	operation.op_code = EffectOperation.OpCode.MODIFY_STAT
	operation.int_value = -2
	operation.stat_type = EffectOperation.StatType.HP_MAX
	operation.duration = DurationSpec.new()
	asserts.assert_true(operation.validate().is_empty(), "Signed negative maximum HP modifier")
	operation.target_spec.kind = TargetSpec.Kind.HERO
	operation.stat_type = EffectOperation.StatType.ATK
	asserts.assert_equal(operation.validate().size(), 1, "Hero has no Attack stat")
	operation.stat_type = 99 as EffectOperation.StatType
	asserts.assert_equal(operation.validate().size(), 1, "Unknown stat")

	operation = EffectOperation.new()
	operation.target_spec = TargetSpec.new()
	for opcode: EffectOperation.OpCode in [EffectOperation.OpCode.EQUIP, EffectOperation.OpCode.UNEQUIP]:
		operation.op_code = opcode
		asserts.assert_equal(operation.validate().size(), 1, "Equipment operation requires slot")
		operation.equipment_slot = EffectOperation.EquipmentSlot.PROTECTION
		asserts.assert_true(operation.validate().is_empty(), "Equipment operation declares its slot")
		operation.equipment_slot = EffectOperation.EquipmentSlot.NONE

	operation.op_code = EffectOperation.OpCode.SUMMON
	operation.target_spec.kind = TargetSpec.Kind.EMPTY_SLOT
	asserts.assert_equal(operation.validate().size(), 1, "Summon needs a definition reference")
	operation.summon_definition_id = &"fixture_creature"
	asserts.assert_true(operation.validate().is_empty(), "Summon targets an empty slot")
	operation.target_spec.kind = TargetSpec.Kind.CREATURE
	asserts.assert_equal(operation.validate().size(), 1, "Summon cannot target an occupied slot")
	operation.summon_definition_id = &""
	operation.op_code = EffectOperation.OpCode.MOVE_CARD_ZONE
	operation.destination_zone = TargetSpec.Zone.DISCARD
	asserts.assert_true(operation.validate().is_empty(), "Move a board Creature out of play")
	operation.target_spec.kind = TargetSpec.Kind.CARD_COPY
	operation.target_spec.zone = TargetSpec.Zone.DISCARD
	asserts.assert_equal(operation.validate().size(), 1, "Reject a move to the same zone")
	operation.destination_zone = TargetSpec.Zone.HAND
	asserts.assert_true(operation.validate().is_empty(), "Move a copy between non-board zones")
	operation.op_code = 99 as EffectOperation.OpCode
	asserts.assert_equal(operation.validate().size(), 1, "Unknown opcode")


func _test_card_context(asserts: TestAsserts) -> void:
	asserts.set_current_test("P012: card and ability context")
	var spell: CardDefinition = _load_card(DAMAGE)
	var creature: CardDefinition = _load_card(FIXTURES + "creature_abilities.tres")
	var equipment: CardDefinition = _load_card(EQUIPMENT)
	if not asserts.assert_true(spell != null and creature != null and equipment != null, "Load context fixtures"):
		return
	spell.abilities[0].activation_cost = CostSpec.new()
	asserts.assert_equal(spell.validate().size(), 1, "Spell cannot charge an activation cost separately")
	spell.target_spec = null
	asserts.assert_equal(spell.validate().size(), 3, "Spell with no cast target fails both play and effect checks")
	var passive: AbilityDefinition = creature.abilities[1]
	passive.condition = null
	asserts.assert_equal(creature.validate().size(), 1, "Condition lifetime needs a predicate")
	passive.operations[0].duration.kind = DurationSpec.Kind.UNTIL_TURN_END
	asserts.assert_equal(creature.validate().size(), 1, "A continuous passive cannot use a timed expiry")
	passive.operations[0].duration.kind = DurationSpec.Kind.WHILE_EQUIPPED
	asserts.assert_equal(creature.validate().size(), 1, "Creature source has no equipped lifetime")
	passive.target_spec = TargetSpec.new()
	passive.target_spec.selection = TargetSpec.Selection.BEARER
	asserts.assert_equal(creature.validate().size(), 2, "Creature source has no bearer")
	equipment.target_spec.relation = TargetSpec.Relation.ENEMY
	asserts.assert_equal(equipment.validate().size(), 1, "Equipment play requires an allied bearer")
	equipment.abilities = [null]
	asserts.assert_equal(equipment.validate().size(), 2, "Reject null ability entries")


func _test_round_trip(asserts: TestAsserts) -> void:
	asserts.set_current_test("P012: ordered nested round trip and isolation")
	var original: CardDefinition = _load_card(FIXTURES + "creature_abilities.tres")
	if not asserts.assert_true(original != null, "Load round-trip source"):
		return
	var damage: EffectOperation = EffectOperation.new()
	damage.int_value = 4
	damage.target_spec = TargetSpec.new()
	damage.target_spec.relation = TargetSpec.Relation.ENEMY
	original.abilities[0].operations.append(damage)
	original.abilities[0].activation_cost.tap = true
	original.abilities[1].condition.required_row = ConditionSpec.Row.DEFENSE
	asserts.assert_true(original.validate().is_empty(), "Compound ability accepts distinct operation targets")
	var path: String = "user://p012_round_trip_%d.tres" % OS.get_process_id()
	if not asserts.assert_equal(ResourceSaver.save(original, path), OK, "Save nested resource graph"):
		return
	var restored: CardDefinition = _load_card(path)
	var independent: CardDefinition = _load_card(path)
	if asserts.assert_true(restored != null and independent != null, "Reload two copies"):
		asserts.assert_true(restored.validate().is_empty(), "Reload validates")
		var active: AbilityDefinition = restored.abilities[0]
		asserts.assert_equal(active.operations[0].op_code, EffectOperation.OpCode.HEAL, "First operation order")
		asserts.assert_equal(active.operations[1].op_code, EffectOperation.OpCode.DAMAGE, "Second operation order")
		asserts.assert_equal(active.operations[0].effective_target(active.target_spec).relation, TargetSpec.Relation.ALLIED, "Inherited target")
		asserts.assert_equal(active.operations[1].effective_target(active.target_spec).relation, TargetSpec.Relation.ENEMY, "Operation override")
		asserts.assert_equal(active.activation_cost.mana, 1, "Nested cost reload")
		asserts.assert_true(active.activation_cost.tap, "Tap requirement reload")
		asserts.assert_equal(restored.abilities[1].condition.required_row, ConditionSpec.Row.DEFENSE, "Nested condition reload")
		asserts.assert_equal(restored.abilities[1].operations[0].duration.kind, DurationSpec.Kind.WHILE_CONDITION_MET, "Nested lifetime reload")
		asserts.assert_equal(restored.abilities[2].trigger_event, AbilityDefinition.TriggerEvent.ON_SUMMON, "Trigger reload")
		active.operations[1].target_spec.relation = TargetSpec.Relation.ANY
		active.operations.remove_at(0)
		active.activation_cost.mana = 9
		restored.abilities[1].condition.required_row = ConditionSpec.Row.ATTACK
		restored.abilities[1].operations[0].duration.kind = DurationSpec.Kind.PERMANENT
		var other: AbilityDefinition = independent.abilities[0]
		asserts.assert_equal(other.operations.size(), 2, "Independent ordered lists")
		asserts.assert_equal(other.operations[1].target_spec.relation, TargetSpec.Relation.ENEMY, "Independent operation targets")
		asserts.assert_equal(other.activation_cost.mana, 1, "Independent costs")
		asserts.assert_equal(independent.abilities[1].condition.required_row, ConditionSpec.Row.DEFENSE, "Independent conditions")
		asserts.assert_equal(independent.abilities[1].operations[0].duration.kind, DurationSpec.Kind.WHILE_CONDITION_MET, "Independent durations")
	asserts.assert_equal(DirAccess.remove_absolute(path), OK, "Remove temporary resource")


func _load_card(path: String) -> CardDefinition:
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardDefinition
