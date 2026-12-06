class_name AbilityDefinition
extends Resource

enum AbilityMode { PASSIVE, ACTIVE, TRIGGERED }
enum TriggerEvent {
	NONE,
	ON_SUMMON,
	ON_DEATH,
	ON_ATTACK,
	ON_DAMAGE_TAKEN,
	ON_DAMAGE_DEALT,
	ON_HEAL,
	ON_RESURRECT,
	ON_TURN_START,
	ON_TURN_END,
	ON_EFFECT_EXPIRED,
	ON_CONTROL_REVERTED,
}

@export var mode: AbilityMode = AbilityMode.PASSIVE
@export var activation_cost: CostSpec
@export var trigger_event: TriggerEvent = TriggerEvent.NONE
@export var target_spec: TargetSpec
@export var condition: ConditionSpec
@export var operations: Array[EffectOperation] = []


func validate(card_target: TargetSpec = null) -> PackedStringArray:
	var errors: PackedStringArray = []
	if not AbilityMode.values().has(mode):
		errors.append("Ability mode must be defined.")
	if activation_cost != null:
		errors.append_array(activation_cost.validate())
		if mode != AbilityMode.ACTIVE:
			errors.append("Only active abilities accept activation costs.")
	if not TriggerEvent.values().has(trigger_event):
		errors.append("Trigger event must be defined.")
	elif (mode == AbilityMode.TRIGGERED) != (trigger_event != TriggerEvent.NONE):
		errors.append("Triggered abilities require an event. Other modes leave it unset.")
	if target_spec != null:
		errors.append_array(target_spec.validate())
	if condition != null:
		errors.append_array(condition.validate())
	if operations.is_empty():
		errors.append("Ability requires at least one operation.")

	var fallback: TargetSpec = target_spec if target_spec != null else card_target
	for index: int in operations.size():
		var operation: EffectOperation = operations[index]
		if operation == null:
			errors.append("operations[%d] is required." % index)
			continue
		for error: String in operation.validate(fallback):
			errors.append("operations[%d]: %s" % [index, error])
		var target: TargetSpec = operation.effective_target(fallback)
		if mode != AbilityMode.ACTIVE and target != null and target.selection == TargetSpec.Selection.CHOSEN:
			errors.append("operations[%d]: Automatic abilities require implicit targets." % index)
		if mode == AbilityMode.PASSIVE and operation.op_code != EffectOperation.OpCode.MODIFY_STAT:
			errors.append("operations[%d]: Passive abilities describe continuous stat modifiers." % index)
		_validate_duration(operation.duration, index, errors)
	return errors


func _validate_duration(duration: DurationSpec, index: int, errors: PackedStringArray) -> void:
	if duration == null:
		return
	if duration.kind == DurationSpec.Kind.WHILE_CONDITION_MET and condition == null:
		errors.append("operations[%d]: WHILE_CONDITION_MET requires an ability condition." % index)
	if mode == AbilityMode.PASSIVE:
		if duration.kind == DurationSpec.Kind.UNTIL_TURN_END or duration.kind == DurationSpec.Kind.UNTIL_NEXT_TURN_START:
			errors.append("operations[%d]: A continuous passive cannot use a turn expiration." % index)
		elif condition != null and duration.kind == DurationSpec.Kind.PERMANENT:
			errors.append("operations[%d]: A conditional passive requires a condition or equipment lifetime." % index)
