class_name CardDefinition
extends Resource
## Printed catalog data. Runtime copies and board state belong to separate entities.

enum CardType { CREATURE, SPELL, EQUIPMENT }
enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }
enum Tribe { NONE, HUMAN, ELF, DWARF, DRAGON }
enum SlotType { WEAPON = 0, PROTECTION = 1 }

@export var definition_id: StringName = &""
@export var display_name: String = ""
@export var card_type: CardType = CardType.CREATURE
@export var rarity: Rarity = Rarity.COMMON
@export_range(0, 20) var mana_cost: int = 1

## Spells and Equipment leave these fields at their schema defaults.
@export_group("Creature")
@export var tribe: Tribe = Tribe.NONE
@export var base_attack: int = 0
@export var base_max_hp: int = 1
@export var base_armor: int = 0
@export var allowed_slots: Array[SlotType] = []

@export_group("Effects")
@export var target_spec: TargetSpec
@export var abilities: Array[AbilityDefinition] = []

@export_group("Presentation")
@export var illustration: Texture2D
@export var frame_style: StringName = &"standard"


## P013 can report these field errors alongside catalog-wide checks.
func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	var identity: String = String(definition_id)
	if identity.is_empty() or identity != identity.strip_edges():
		errors.append("definition_id: Must be nonempty and have no surrounding whitespace.")
	if display_name.strip_edges().is_empty():
		errors.append("display_name: Required.")
	if not Rarity.values().has(rarity):
		errors.append("rarity: Must be a defined Rarity.")
	if mana_cost < 0 or mana_cost > 20:
		errors.append("mana_cost: Must be between 0 and 20.")
	if String(frame_style).strip_edges().is_empty():
		errors.append("frame_style: Required.")

	match card_type:
		CardType.CREATURE:
			_validate_creature(errors)
		CardType.SPELL, CardType.EQUIPMENT:
			if tribe != Tribe.NONE:
				errors.append("tribe: Must be NONE for Spells and Equipment.")
			if base_attack != 0:
				errors.append("base_attack: Must stay at its default for Spells and Equipment.")
			if base_max_hp != 1:
				errors.append("base_max_hp: Must stay at its default for Spells and Equipment.")
			if base_armor != 0:
				errors.append("base_armor: Must stay at its default for Spells and Equipment.")
			if not allowed_slots.is_empty():
				errors.append("allowed_slots: Only applicable to Creatures.")
		_:
			errors.append("card_type: Must be a defined CardType.")
	_validate_effects(errors)
	return errors


func _validate_effects(errors: PackedStringArray) -> void:
	if target_spec != null:
		for error: String in target_spec.validate():
			errors.append("target_spec." + error)
	match card_type:
		CardType.CREATURE:
			if target_spec != null:
				errors.append("target_spec: Creature abilities declare their own targets.")
		CardType.SPELL:
			if target_spec == null or target_spec.selection != TargetSpec.Selection.CHOSEN:
				errors.append("target_spec: A Spell requires a chosen card target.")
			if abilities.is_empty():
				errors.append("abilities: A Spell requires a cast ability.")
		CardType.EQUIPMENT:
			if target_spec == null or (
				target_spec.kind != TargetSpec.Kind.CREATURE
				or target_spec.selection != TargetSpec.Selection.CHOSEN
				or target_spec.relation != TargetSpec.Relation.ALLIED
				or target_spec.count != 1
			):
				errors.append("target_spec: Equipment requires one chosen allied Creature as its bearer.")

	var cast_target: TargetSpec = target_spec if card_type == CardType.SPELL else null
	for index: int in abilities.size():
		var ability: AbilityDefinition = abilities[index]
		if ability == null:
			errors.append("abilities[%d]: Required." % index)
			continue
		for error: String in ability.validate(cast_target):
			errors.append("abilities[%d].%s" % [index, error])
		if card_type == CardType.SPELL:
			if ability.mode != AbilityDefinition.AbilityMode.ACTIVE:
				errors.append("abilities[%d].mode: A Spell casts in ACTIVE mode." % index)
			if ability.activation_cost != null:
				errors.append("abilities[%d].activation_cost: A Spell uses its printed card cost." % index)
			if ability.condition != null:
				errors.append("abilities[%d].condition: A Spell has no Creature row condition." % index)
		_validate_ability_context(ability, cast_target, index, errors)


func _validate_ability_context(ability: AbilityDefinition, cast_target: TargetSpec, index: int, errors: PackedStringArray) -> void:
	var fallback: TargetSpec = ability.target_spec if ability.target_spec != null else cast_target
	for operation_index: int in ability.operations.size():
		var operation: EffectOperation = ability.operations[operation_index]
		if operation == null:
			continue
		var target: TargetSpec = operation.effective_target(fallback)
		var operation_path: String = "abilities[%d].operations[%d]" % [index, operation_index]
		if target != null:
			var target_path: String = "target_spec"
			if operation.target_spec != null:
				target_path = operation_path + ".target_spec"
			elif ability.target_spec != null:
				target_path = "abilities[%d].target_spec" % index
			if target.selection == TargetSpec.Selection.BEARER and card_type != CardType.EQUIPMENT:
				errors.append(target_path + ".selection: BEARER requires an Equipment source.")
			if target.selection == TargetSpec.Selection.SELF and card_type != CardType.CREATURE:
				errors.append(target_path + ".selection: SELF requires a Creature source.")
		if operation.duration != null and operation.duration.kind == DurationSpec.Kind.WHILE_EQUIPPED and card_type != CardType.EQUIPMENT:
			errors.append(operation_path + ".duration.kind: WHILE_EQUIPPED requires an Equipment source.")


func _validate_creature(errors: PackedStringArray) -> void:
	if tribe == Tribe.NONE or not Tribe.values().has(tribe):
		errors.append("tribe: Must be a defined Creature tribe.")
	if base_attack < 0:
		errors.append("base_attack: Must be nonnegative.")
	if base_max_hp < 1:
		errors.append("base_max_hp: Must be positive.")
	if base_armor < 0:
		errors.append("base_armor: Must be nonnegative.")
	if tribe == Tribe.DRAGON and not allowed_slots.is_empty():
		errors.append("allowed_slots: Dragons cannot have equipment slots (Q253).")
	for index: int in allowed_slots.size():
		var slot: SlotType = allowed_slots[index]
		if not SlotType.values().has(slot) or allowed_slots.count(slot) > 1:
			errors.append("allowed_slots[%d]: Slots must be distinct Weapon or Protection slots." % index)
			break
