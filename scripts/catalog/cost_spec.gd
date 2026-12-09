class_name CostSpec
extends Resource
## Costs of a voluntary ability activation. Card play uses CardDefinition.mana_cost.

@export var mana: int = 0
@export var tap: bool = false
@export var charges: int = 0


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if mana < 0:
		errors.append("mana: Activation mana must be nonnegative.")
	if charges < 0:
		errors.append("charges: Activation charges must be nonnegative.")
	return errors
