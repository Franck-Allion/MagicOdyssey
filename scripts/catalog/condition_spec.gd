class_name ConditionSpec
extends Resource
## Predicate on the source Creature or, for Equipment, its bearer.

enum Row { ATTACK, DEFENSE }

@export var required_row: Row = Row.ATTACK


func validate() -> PackedStringArray:
	return [] if Row.values().has(required_row) else ["required_row: Condition row must be ATTACK or DEFENSE."]
