class_name EffectOperation
extends Resource
## An atomic effect payload. Resolution consumes operations in their authored order.

enum OpCode { DAMAGE, HEAL, ADD_SHIELD, MODIFY_STAT, EQUIP, UNEQUIP, SUMMON, MOVE_CARD_ZONE }
enum StatType { NONE = -1, ATK = 0, HP_MAX, ARMOR }
enum EquipmentSlot { NONE = -1, WEAPON = 0, PROTECTION = 1 }

@export var op_code: OpCode = OpCode.DAMAGE
@export var int_value: int = 0
@export var stat_type: StatType = StatType.NONE
@export var duration: DurationSpec
## Overrides the ability or card target for this operation in a compound sequence.
@export var target_spec: TargetSpec
@export var equipment_slot: EquipmentSlot = EquipmentSlot.NONE
@export var summon_definition_id: StringName = &""
@export var destination_zone: TargetSpec.Zone = TargetSpec.Zone.NONE


func effective_target(fallback: TargetSpec) -> TargetSpec:
	return target_spec if target_spec != null else fallback


func validate(fallback: TargetSpec = null) -> PackedStringArray:
	var errors: PackedStringArray = []
	if not OpCode.values().has(op_code):
		return ["op_code: Operation opcode must be defined."]
	var target: TargetSpec = effective_target(fallback)
	if target == null:
		errors.append("target_spec: Operation requires a target.")
	else:
		var target_field: String = "target_spec." if target_spec != null else "effective_target."
		for error: String in target.validate():
			errors.append(target_field + error)

	match op_code:
		OpCode.DAMAGE, OpCode.HEAL, OpCode.ADD_SHIELD:
			if int_value <= 0:
				errors.append("int_value: Damage, healing and shield amounts must be positive.")
			if target != null and target.kind != TargetSpec.Kind.CREATURE and target.kind != TargetSpec.Kind.HERO:
				errors.append("effective_target.kind: Damage, healing and shield effects require a Creature or Hero.")
		OpCode.MODIFY_STAT:
			if int_value == 0:
				errors.append("int_value: A stat modifier requires a nonzero signed value.")
			if stat_type == StatType.NONE or not StatType.values().has(stat_type):
				errors.append("stat_type: MODIFY_STAT requires a defined stat.")
			if target != null:
				var supports_stat: bool = target.kind == TargetSpec.Kind.CREATURE or (
					target.kind == TargetSpec.Kind.HERO and stat_type != StatType.ATK
				)
				if not supports_stat:
					errors.append("stat_type: Stat modifier is incompatible with the target kind.")
		OpCode.EQUIP, OpCode.UNEQUIP:
			if equipment_slot != EquipmentSlot.WEAPON and equipment_slot != EquipmentSlot.PROTECTION:
				errors.append("equipment_slot: Equipment operations require a Weapon or Protection slot.")
			if target != null and (target.kind != TargetSpec.Kind.CREATURE or target.count != 1):
				errors.append("effective_target: Equipment operations require one Creature.")
		OpCode.SUMMON:
			var identity: String = String(summon_definition_id)
			if identity.is_empty() or identity != identity.strip_edges():
				errors.append("summon_definition_id: SUMMON requires a definition ID without surrounding whitespace.")
			if target != null and (target.kind != TargetSpec.Kind.EMPTY_SLOT or target.count != 1):
				errors.append("effective_target: SUMMON requires one empty board slot.")
		OpCode.MOVE_CARD_ZONE:
			if not TargetSpec.Zone.values().has(destination_zone) or destination_zone == TargetSpec.Zone.NONE or destination_zone == TargetSpec.Zone.BOARD:
				errors.append("destination_zone: MOVE_CARD_ZONE requires a non-board destination.")
			if target != null:
				if target.kind != TargetSpec.Kind.CARD_COPY and target.kind != TargetSpec.Kind.CREATURE:
					errors.append("effective_target.kind: MOVE_CARD_ZONE requires a card copy or board Creature.")
				elif target.kind == TargetSpec.Kind.CARD_COPY and target.zone == destination_zone:
					errors.append("destination_zone: MOVE_CARD_ZONE requires different source and destination zones.")
	_validate_unused_parameters(errors)
	return errors


func _validate_unused_parameters(errors: PackedStringArray) -> void:
	if op_code != OpCode.MODIFY_STAT and stat_type != StatType.NONE:
		errors.append("stat_type: Only MODIFY_STAT accepts a stat.")
	if op_code not in [OpCode.DAMAGE, OpCode.HEAL, OpCode.ADD_SHIELD, OpCode.MODIFY_STAT] and int_value != 0:
		errors.append("int_value: This operation does not accept a numeric value.")
	if op_code != OpCode.EQUIP and op_code != OpCode.UNEQUIP and equipment_slot != EquipmentSlot.NONE:
		errors.append("equipment_slot: Only equipment operations accept an equipment slot.")
	if op_code != OpCode.SUMMON and not summon_definition_id.is_empty():
		errors.append("summon_definition_id: Only SUMMON accepts a definition ID.")
	if op_code != OpCode.MOVE_CARD_ZONE and destination_zone != TargetSpec.Zone.NONE:
		errors.append("destination_zone: Only MOVE_CARD_ZONE accepts a destination zone.")
	if op_code == OpCode.ADD_SHIELD or op_code == OpCode.MODIFY_STAT:
		if duration == null:
			errors.append("duration: Shield grants and stat modifiers require an explicit duration.")
		else:
			for error: String in duration.validate():
				errors.append("duration." + error)
	elif duration != null:
		errors.append("duration: Instantaneous operations do not accept a duration.")
