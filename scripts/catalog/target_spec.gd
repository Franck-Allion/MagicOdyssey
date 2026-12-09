class_name TargetSpec
extends Resource
## Relative to the effect's controller. Runtime target IDs belong to commands.

enum Kind { CREATURE, HERO, CARD_COPY, EMPTY_SLOT }
enum Selection { CHOSEN, SELF, BEARER }
enum Relation { ANY, ALLIED, ENEMY }
enum Row { ANY, ATTACK, DEFENSE }
enum Zone { NONE, DECK, HAND, BOARD, DISCARD, BANISHED }

@export var kind: Kind = Kind.CREATURE
@export var selection: Selection = Selection.CHOSEN
@export var relation: Relation = Relation.ANY
@export var count: int = 1
@export var row: Row = Row.ANY
## Zero leaves the column unconstrained.
@export_range(0, 6) var column: int = 0
@export var zone: Zone = Zone.NONE


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if not Kind.values().has(kind):
		errors.append("kind: Unknown target kind.")
	if not Selection.values().has(selection):
		errors.append("selection: Unknown target selection.")
	if not Relation.values().has(relation):
		errors.append("relation: Unknown target relation.")
	if not Row.values().has(row):
		errors.append("row: Unknown target row.")
	if not Zone.values().has(zone):
		errors.append("zone: Unknown target zone.")
	if count < 1:
		errors.append("count: Target count must be positive.")
	if column < 0 or column > 6:
		errors.append("column: Target column must be between 0 and 6.")
	if kind != Kind.CREATURE and kind != Kind.EMPTY_SLOT and (row != Row.ANY or column != 0):
		var field: String = "row" if row != Row.ANY else "column"
		errors.append(field + ": Only Creature and empty slot targets have battlefield coordinates.")
	if kind == Kind.CARD_COPY:
		if zone == Zone.NONE or zone == Zone.BOARD:
			errors.append("zone: Card copy targets require a non-board zone. Use a Creature target for the board.")
	elif zone != Zone.NONE:
		errors.append("zone: Only card copy targets declare a zone.")
	if selection != Selection.CHOSEN and (
		kind != Kind.CREATURE or count != 1 or relation != Relation.ANY or row != Row.ANY or column != 0
	):
		errors.append("selection: SELF and BEARER each identify one Creature without extra filters.")
	return errors
