class_name CardDefinition
extends Resource
## Printed catalog data. Runtime copies and board state belong to separate entities.

enum CardType { CREATURE, SPELL, EQUIPMENT }
enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }
enum Tribe { NONE, HUMAN, ELF, DWARF, DRAGON }
enum SlotType { WEAPON, PROTECTION }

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

@export_group("Presentation")
@export var illustration: Texture2D
@export var frame_style: StringName = &"standard"


## P013 can report these field errors alongside catalog-wide checks.
func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	var identity: String = String(definition_id)
	if identity.is_empty() or identity != identity.strip_edges():
		errors.append("definition_id must be nonempty and have no surrounding whitespace.")
	if display_name.strip_edges().is_empty():
		errors.append("display_name is required.")
	if not Rarity.values().has(rarity):
		errors.append("rarity must be a defined Rarity.")
	if mana_cost < 0 or mana_cost > 20:
		errors.append("mana_cost must be between 0 and 20.")
	if String(frame_style).strip_edges().is_empty():
		errors.append("frame_style is required.")

	match card_type:
		CardType.CREATURE:
			_validate_creature(errors)
		CardType.SPELL, CardType.EQUIPMENT:
			if tribe != Tribe.NONE:
				errors.append("tribe must be NONE for Spells and Equipment.")
			if base_attack != 0 or base_max_hp != 1 or base_armor != 0:
				errors.append("Creature base stats must stay at their defaults for Spells and Equipment.")
			if not allowed_slots.is_empty():
				errors.append("allowed_slots is only applicable to Creatures.")
		_:
			errors.append("card_type must be a defined CardType.")
	return errors


func _validate_creature(errors: PackedStringArray) -> void:
	if tribe == Tribe.NONE or not Tribe.values().has(tribe):
		errors.append("tribe must be a defined Creature tribe.")
	if base_attack < 0:
		errors.append("base_attack must be nonnegative.")
	if base_max_hp < 1:
		errors.append("base_max_hp must be positive.")
	if base_armor < 0:
		errors.append("base_armor must be nonnegative.")
	if tribe == Tribe.DRAGON and not allowed_slots.is_empty():
		errors.append("Dragons cannot have equipment slots (Q253).")
	for slot: SlotType in allowed_slots:
		if not SlotType.values().has(slot) or allowed_slots.count(slot) > 1:
			errors.append("allowed_slots must contain distinct Weapon or Protection slots.")
			break
