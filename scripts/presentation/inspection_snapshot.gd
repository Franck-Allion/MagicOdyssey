class_name InspectionSnapshot
extends RefCounted
## Authoritative presentation snapshot. No stacking, expiry or combat resolution.
enum Clock { PERMANENT, TURN_END, NEXT_PERSONAL_TURN, EQUIPPED, CONSUMED, EVENT }

class Duration extends RefCounted:
	var clock: Clock = Clock.PERMANENT
	var event_text: String = ""
	var remaining_text: String = ""
	func label() -> String:
		if not remaining_text.is_empty():
			return remaining_text
		match clock:
			Clock.TURN_END: return "Expires at the end of the current turn."
			Clock.NEXT_PERSONAL_TURN: return "Expires at the start of your next personal turn."
			Clock.EQUIPPED: return "Lasts until unequipped."
			Clock.CONSUMED: return "Until consumed."
			Clock.EVENT: return event_text
			_: return "Permanent."
	func copy() -> Duration:
		var value: Duration = Duration.new()
		value.clock = clock
		value.event_text = event_text
		value.remaining_text = remaining_text
		return value
	func is_valid() -> bool:
		return clock != Clock.EVENT or not event_text.strip_edges().is_empty()

class Modifier extends RefCounted:
	var modifier_id: StringName = &""
	var attribute: String = ""
	var resolved_change: int = 0
	var source_id: StringName = &""
	var source_name: String = ""
	# Provider supplies ordered, resolved checkpoints. The view never computes stacking.
	var before: int = 0
	var after: int = 0
	var duration: Duration = Duration.new()
	func copy() -> Modifier:
		var value: Modifier = Modifier.new()
		value.modifier_id = modifier_id
		value.attribute = attribute
		value.resolved_change = resolved_change
		value.source_id = source_id
		value.source_name = source_name
		value.before = before
		value.after = after
		value.duration = duration.copy()
		return value

class Attribute extends RefCounted:
	var name: String = ""
	var printed: int = 0
	var effective: int = 0
	var modifiers: Array[Modifier] = []
	func is_valid() -> bool:
		if name.is_empty() or effective < 0 or printed < 0:
			return false
		var checkpoint: int = printed
		for modifier: Modifier in modifiers:
			if modifier == null or modifier.before != checkpoint or modifier.source_id.is_empty() or modifier.modifier_id.is_empty() or modifier.attribute != name or modifier.before + modifier.resolved_change != modifier.after or modifier.source_name.is_empty() or modifier.duration == null or not modifier.duration.is_valid():
				return false
			checkpoint = modifier.after
		return checkpoint == effective
	func copy() -> Attribute:
		var value: Attribute = Attribute.new()
		value.name = name
		value.printed = printed
		value.effective = effective
		for modifier: Modifier in modifiers:
			value.modifiers.append(modifier.copy())
		return value

class Status extends RefCounted:
	var status_id: StringName = &""
	var name: String = ""
	var explanation: String = ""
	var source_id: StringName = &""
	var source_name: String = ""
	var stacks: int = 1
	var duration: Duration = Duration.new()
	func copy() -> Status:
		var value: Status = Status.new()
		value.status_id = status_id
		value.name = name
		value.explanation = explanation
		value.source_id = source_id
		value.source_name = source_name
		value.stacks = stacks
		value.duration = duration.copy()
		return value

class Attachment extends RefCounted:
	var kind: CardPresentationModel.EquipmentKind = CardPresentationModel.EquipmentKind.WEAPON
	var source_id: StringName = &""
	var card: CardPresentationModel
	func copy() -> Attachment:
		var value: Attachment = Attachment.new()
		value.kind = kind
		value.source_id = source_id
		value.card = card.snapshot() if card != null else null
		return value

class Creature extends RefCounted:
	var attack: Attribute
	var maximum_health: Attribute
	var armor: Attribute
	var shield: Attribute
	var current_health: int = 0
	var wounds: int = 0
	var attachments: Array[Attachment] = []
	var statuses: Array[Status] = []
	func copy() -> Creature:
		var value: Creature = Creature.new()
		value.attack = attack.copy()
		value.maximum_health = maximum_health.copy()
		value.armor = armor.copy()
		value.shield = shield.copy()
		value.current_health = current_health
		value.wounds = wounds
		for item: Attachment in attachments:
			value.attachments.append(item.copy())
		for status: Status in statuses:
			value.statuses.append(status.copy())
		return value

class Detail extends RefCounted:
	var heading: String = ""
	var text: String = ""
	func _init(p_heading: String = "", p_text: String = "") -> void:
		heading = p_heading
		text = p_text
	func copy() -> Detail:
		return Detail.new(heading, text)

var instance_id: StringName = &""
var battlefield_subject: bool = false
var revision: int = 0
var printed: CardPresentationModel
var creature: Creature
var details: Array[Detail] = []

func is_valid() -> bool:
	if instance_id.is_empty() or revision < 0 or printed == null or printed.title.is_empty() or printed.cost < 0:
		return false
	for detail: Detail in details:
		if detail == null or detail.heading.is_empty() or detail.text.is_empty():
			return false
	if printed.category != CardContentOverlay.Category.CREATURE:
		return creature == null and not battlefield_subject
	if creature == null:
		return not battlefield_subject
	for attribute: Attribute in [creature.attack, creature.maximum_health, creature.armor, creature.shield]:
		if attribute == null or not attribute.is_valid():
			return false
	if creature.attack.printed != printed.attack or creature.maximum_health.printed != printed.max_health or creature.armor.printed != printed.native_armor or creature.shield.printed != printed.shield:
		return false
	if creature.current_health < 0 or creature.current_health > creature.maximum_health.effective or creature.wounds != creature.maximum_health.effective - creature.current_health:
		return false
	var kinds: Array[CardPresentationModel.EquipmentKind] = []
	for item: Attachment in creature.attachments:
		if item == null or kinds.has(item.kind) or item.kind == CardPresentationModel.EquipmentKind.UNSPECIFIED:
			return false
		kinds.append(item.kind)
		if item.card != null and (item.source_id.is_empty() or item.card.category != CardContentOverlay.Category.EQUIPMENT or item.card.equipment_kind != item.kind):
			return false
	for status: Status in creature.statuses:
		if status == null or status.status_id.is_empty() or status.name.is_empty() or status.source_id.is_empty() or status.source_name.is_empty() or status.stacks < 1 or status.duration == null or not status.duration.is_valid():
			return false
	return true

func copy() -> InspectionSnapshot:
	var value: InspectionSnapshot = InspectionSnapshot.new()
	value.instance_id = instance_id
	value.battlefield_subject = battlefield_subject
	value.revision = revision
	value.printed = printed.snapshot()
	value.creature = creature.copy() if creature != null else null
	for detail: Detail in details:
		value.details.append(detail.copy())
	return value

func tooltip_text() -> String:
	if creature == null:
		return printed.title + "\n" + CardContentOverlay.category_name(printed.category) + " · Mana %d" % printed.cost
	var text: String = "%s\nAttack %d   Health %d / %d\nArmor %d   Shield %d" % [printed.title, creature.attack.effective, creature.current_health, creature.maximum_health.effective, creature.armor.effective, creature.shield.effective]
	for status: Status in creature.statuses.slice(0, 2):
		text += "\n%s · %s" % [status.name, status.duration.label()]
	if creature.statuses.size() > 2:
		text += "\n+%d effects · Click for details" % (creature.statuses.size() - 2)
	return text

func duration_signature() -> String:
	var value: String = ""
	if creature != null:
		for stat: Attribute in [creature.attack, creature.maximum_health, creature.armor, creature.shield]:
			for modifier: Modifier in stat.modifiers:
				value += "%s:%s|" % [modifier.modifier_id, modifier.duration.label()]
		for status: Status in creature.statuses:
			value += "%s:%s|" % [status.status_id, status.duration.label()]
	return value

