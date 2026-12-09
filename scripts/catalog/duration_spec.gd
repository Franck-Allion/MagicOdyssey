class_name DurationSpec
extends Resource
## Declares the expiration rule. The applied effect owns its clock and source.

enum Kind {
	PERMANENT,
	## Cleanup of the current turn, after turn-end triggers.
	UNTIL_TURN_END,
	WHILE_EQUIPPED,
	WHILE_CONDITION_MET,
	## Early expiration on the applying camp's next personal turn.
	UNTIL_NEXT_TURN_START,
}

@export var kind: Kind = Kind.PERMANENT


func validate() -> PackedStringArray:
	return [] if Kind.values().has(kind) else ["kind: Duration kind must be defined."]
