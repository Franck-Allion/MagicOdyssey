extends RefCounted

const FIXTURES: String = "res://resources/fixtures/p011/"


func run_suite(asserts: TestAsserts) -> void:
	_test_validation(asserts)
	_test_fixtures(asserts)
	_test_round_trip(asserts)


func _test_validation(asserts: TestAsserts) -> void:
	asserts.set_current_test("P011: printed definition validation")
	var card: CardDefinition = CardDefinition.new()
	asserts.assert_equal(card.validate().size(), 3, "New Creature requires identity, name, and tribe")
	card.definition_id = &" fixture "
	card.display_name = " "
	card.card_type = 99 as CardDefinition.CardType
	card.rarity = 99 as CardDefinition.Rarity
	card.mana_cost = -1
	card.frame_style = &""
	asserts.assert_equal(card.validate().size(), 6, "Reject missing identity and invalid shared fields")

	card.definition_id = &"valid_id"
	card.display_name = "Printed Name"
	card.card_type = CardDefinition.CardType.CREATURE
	card.rarity = CardDefinition.Rarity.EPIC
	card.frame_style = &"standard"
	card.tribe = 99 as CardDefinition.Tribe
	card.mana_cost = 21
	card.base_attack = -1
	card.base_max_hp = 0
	card.base_armor = -1
	asserts.assert_equal(card.validate(), PackedStringArray([
		"mana_cost: Must be between 0 and 20.",
		"tribe: Must be a defined Creature tribe.",
		"base_attack: Must be nonnegative.",
		"base_max_hp: Must be positive.",
		"base_armor: Must be nonnegative.",
	]), "Identify invalid Creature fields")

	card.tribe = CardDefinition.Tribe.ELF
	card.mana_cost = 20
	card.base_attack = 0
	card.base_max_hp = 1
	card.base_armor = 0
	asserts.assert_true(card.validate().is_empty(), "Accept valid boundaries and zero slots")
	card.allowed_slots = [CardDefinition.SlotType.PROTECTION]
	asserts.assert_true(card.validate().is_empty(), "Accept a single slot")
	card.allowed_slots = [CardDefinition.SlotType.WEAPON, CardDefinition.SlotType.PROTECTION]
	asserts.assert_true(card.validate().is_empty(), "Accept one slot of each type")
	card.allowed_slots.append(CardDefinition.SlotType.WEAPON)
	asserts.assert_equal(card.validate().size(), 1, "Reject excess or duplicate slots")
	card.allowed_slots = [99 as CardDefinition.SlotType]
	asserts.assert_equal(card.validate().size(), 1, "Reject an unknown slot value")

	card.allowed_slots = [CardDefinition.SlotType.WEAPON]
	card.base_max_hp = 2
	for category: CardDefinition.CardType in [CardDefinition.CardType.SPELL, CardDefinition.CardType.EQUIPMENT]:
		card.card_type = category
		var expected: PackedStringArray = [
			"tribe: Must be NONE for Spells and Equipment.",
			"base_max_hp: Must stay at its default for Spells and Equipment.",
			"allowed_slots: Only applicable to Creatures.",
		]
		if category == CardDefinition.CardType.SPELL:
			expected.append("target_spec: A Spell requires a chosen card target.")
			expected.append("abilities: A Spell requires a cast ability.")
		else:
			expected.append("target_spec: Equipment requires one chosen allied Creature as its bearer.")
		asserts.assert_equal(card.validate(), expected, "Reject Creature fields and missing play data")


func _test_fixtures(asserts: TestAsserts) -> void:
	asserts.set_current_test("P011: typed resource fixtures")
	var paths: Array[String] = ["creature.tres", "spell.tres", "equipment.tres"]
	for category: CardDefinition.CardType in CardDefinition.CardType.values():
		var definition: CardDefinition = _load_fixture(paths[category])
		if asserts.assert_true(definition != null, "Load " + paths[category]):
			asserts.assert_equal(definition.card_type, category, "Serialized category")
			asserts.assert_true(definition.validate().is_empty(), "Valid fixture")
	var dragon: CardDefinition = _load_fixture("invalid_dragon.tres")
	if asserts.assert_true(dragon != null, "Load invalid Dragon fixture"):
		asserts.assert_equal(dragon.validate(), PackedStringArray([
			"allowed_slots: Dragons cannot have equipment slots (Q253).",
		]), "Reject printed Dragon equipment capacity")
		dragon.allowed_slots.clear()
		asserts.assert_true(dragon.validate().is_empty(), "Dragon with empty capacity is valid")


func _test_round_trip(asserts: TestAsserts) -> void:
	asserts.set_current_test("P011: Inspector fields and .tres round-trip")
	var original: CardDefinition = _load_fixture("creature.tres")
	var independent: CardDefinition = _load_fixture("creature.tres")
	if not asserts.assert_true(original != null and independent != null, "Two independent fixture loads"):
		return
	asserts.assert_not_equal(original, independent, "Uncached reload creates a separate definition")
	independent.allowed_slots.clear()
	independent.base_armor = 0
	asserts.assert_equal(original.allowed_slots.size(), 2, "Slot arrays are independent")
	asserts.assert_equal(original.base_armor, 1, "Scalar values are independent")

	var illustration: GradientTexture2D = GradientTexture2D.new()
	illustration.gradient = Gradient.new()
	original.illustration = illustration
	original.frame_style = &"fixture_frame"
	var path: String = "user://p011_round_trip_%d.tres" % OS.get_process_id()
	var saved: Error = ResourceSaver.save(original, path)
	if not asserts.assert_equal(saved, OK, "Save printed definition"):
		return
	var restored: CardDefinition = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as CardDefinition
	if asserts.assert_true(restored != null, "Reload saved definition"):
		var fields: Array[StringName] = [
			&"definition_id", &"display_name", &"card_type", &"rarity", &"tribe", &"mana_cost",
			&"base_attack", &"base_max_hp", &"base_armor", &"allowed_slots", &"frame_style",
		]
		for field: StringName in fields:
			asserts.assert_equal(restored.get(field), original.get(field), "Round-trip " + field)
		asserts.assert_true(restored.illustration is GradientTexture2D, "Typed illustration reloads")
		asserts.assert_true(restored.validate().is_empty(), "Reloaded definition is valid")
		fields.append(&"illustration")
		for property: Dictionary in restored.get_property_list():
			var field: StringName = property["name"]
			if field in fields and (int(property["usage"]) & PROPERTY_USAGE_EDITOR) != 0:
				fields.erase(field)
		asserts.assert_true(fields.is_empty(), "All printed fields are editable in the Inspector")
	asserts.assert_equal(DirAccess.remove_absolute(path), OK, "Remove temporary round-trip resource")


func _load_fixture(filename: String) -> CardDefinition:
	return ResourceLoader.load(FIXTURES + filename, "", ResourceLoader.CACHE_MODE_IGNORE) as CardDefinition
