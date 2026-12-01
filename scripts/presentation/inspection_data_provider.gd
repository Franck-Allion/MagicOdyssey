class_name InspectionDataProvider
extends RefCounted
## Copy-in/copy-out boundary for a future authoritative presenter adapter.
signal changed(instance_id: StringName)
signal removed(instance_id: StringName)
var _subjects: Dictionary[StringName, InspectionSnapshot] = {}
var _card_details: Dictionary[String, InspectionSnapshot] = {}

func register_card(snapshot: InspectionSnapshot) -> bool:
	if snapshot == null or not snapshot.is_valid() or snapshot.printed.card_id.is_empty():
		return false
	_card_details[snapshot.printed.card_id] = snapshot.copy()
	return true

func card_snapshot(model: CardPresentationModel, instance_id: StringName) -> InspectionSnapshot:
	var template: InspectionSnapshot = _card_details.get(model.card_id)
	var snapshot: InspectionSnapshot = template.copy() if template != null else InspectionSnapshot.new()
	snapshot.instance_id = instance_id
	snapshot.printed = model.snapshot()
	snapshot.battlefield_subject = false
	snapshot.creature = null
	return snapshot

func publish(snapshot: InspectionSnapshot) -> bool:
	if snapshot == null or not snapshot.is_valid():
		return false
	var previous: InspectionSnapshot = _subjects.get(snapshot.instance_id)
	if previous != null and snapshot.revision <= previous.revision:
		return false
	_subjects[snapshot.instance_id] = snapshot.copy()
	changed.emit(snapshot.instance_id)
	return true

func resolve(instance_id: StringName) -> InspectionSnapshot:
	var snapshot: InspectionSnapshot = _subjects.get(instance_id)
	return snapshot.copy() if snapshot != null else null

func erase(instance_id: StringName) -> void:
	if _subjects.erase(instance_id):
		removed.emit(instance_id)

