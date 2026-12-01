class_name InspectionController
extends Control
var provider: InspectionDataProvider = InspectionDataProvider.new()
var panel: InspectorPanel
var tooltip: TacticalTooltip
var selected_id: StringName = &""
var hovered_id: StringName = &""
var _slots: Dictionary[Vector3i, StringName] = {}
var _screen: Control
var _fan: CombatPreviewCards
var _return_snapshot: InspectionSnapshot
var _hovered_slot: Vector3i = Vector3i(-1,-1,-1)
var _hand_sources: Dictionary[int, CardPresentationModel] = {}
var _tooltip_duration: String = ""

func setup(screen: Control) -> void:
	_screen = screen
	theme = UIDesignTokens.THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 200
	panel = InspectorPanel.new()
	add_child(panel)
	tooltip = TacticalTooltip.new()
	add_child(tooltip)
	panel.close_requested.connect(close)
	panel.attachment_requested.connect(_inspect_attachment)
	panel.back_button.pressed.connect(_back)
	provider.changed.connect(_refresh)
	provider.removed.connect(_removed)
	screen.connect("slot_hovered", _slot_hovered)
	screen.connect("slot_unhovered", _slot_unhovered)
	screen.connect("slot_selected", _slot_selected)
	_fan = screen.get_node("CombatLayout/PlayerHandZone/Fan") as CombatPreviewCards
	_fan.inspection_requested.connect(inspect_hand)
	resized.connect(_layout)
	set_process(true)
	_layout()

func _layout() -> void:
	if panel != null:
		panel.fit_to_viewport(size)

func bind_slot(identity: Vector3i, snapshot: InspectionSnapshot) -> bool:
	if snapshot == null or not snapshot.battlefield_subject or not provider.publish(snapshot):
		return false
	var old_id: StringName = _slots.get(identity, &"")
	_slots[identity] = snapshot.instance_id
	if not old_id.is_empty() and old_id != snapshot.instance_id:
		provider.erase(old_id)
	return true

func open(instance_id: StringName) -> bool:
	var snapshot: InspectionSnapshot = provider.resolve(instance_id)
	if snapshot == null or not panel.present(snapshot):
		return false
	selected_id = instance_id
	_fan.inspection_input_blocked = true
	_return_snapshot = null
	panel.back_button.hide()
	tooltip.hide()
	print("INSPECTOR_OPEN ", instance_id)
	return true

func close() -> void:
	if panel == null or not panel.visible:
		return
	panel.hide()
	_fan.inspection_input_blocked = false
	if is_inside_tree():
		_fan.call("_on_pointer_motion", get_global_mouse_position())
	tooltip.hide()
	selected_id = &""
	_return_snapshot = null
	print("INSPECTOR_CLOSED")

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and panel.visible:
		close()
		get_viewport().set_input_as_handled()

func inspect_hand(model: CardPresentationModel, index: int) -> void:
	if model == null or index < 0 or index >= _fan.get_child_count():
		return
	_hand_sources[index] = (_fan.get_child(index) as CardView).get_model() as CardPresentationModel
	var snapshot: InspectionSnapshot = provider.card_snapshot(model, StringName("hand_%d" % index))
	var previous: InspectionSnapshot = provider.resolve(snapshot.instance_id)
	snapshot.revision = previous.revision + 1 if previous != null else 0
	if provider.publish(snapshot):
		open(snapshot.instance_id)

func _inspect_attachment(source_id: StringName, card: CardPresentationModel) -> void:
	var parent: InspectionSnapshot = provider.resolve(selected_id)
	if parent == null:
		return
	var child: InspectionSnapshot = provider.card_snapshot(card, source_id)
	var previous: InspectionSnapshot = provider.resolve(source_id)
	child.revision = previous.revision + 1 if previous != null else 0
	if not provider.publish(child):
		return
	if open(source_id):
		_return_snapshot = parent
		panel.back_button.show()

func _back() -> void:
	if _return_snapshot == null:
		return
	var parent_id: StringName = _return_snapshot.instance_id
	_return_snapshot = null
	open(parent_id)

func _refresh(instance_id: StringName) -> void:
	if selected_id == instance_id and panel.visible:
		var position_before: int = panel.scroll.scroll_vertical
		panel.present(provider.resolve(instance_id))
		panel.scroll.set_deferred("scroll_vertical", position_before)
		print("INSPECTOR_REFRESH ", instance_id)
	if hovered_id == instance_id and tooltip.visible:
		var snapshot: InspectionSnapshot = provider.resolve(instance_id)
		tooltip.present(snapshot.tooltip_text(), get_local_mouse_position(), size)
		if snapshot.duration_signature() != _tooltip_duration:
			tooltip.pulse_duration()
		_tooltip_duration = snapshot.duration_signature()

func _removed(instance_id: StringName) -> void:
	if selected_id == instance_id:
		close()
	if hovered_id == instance_id:
		hovered_id = &""
		tooltip.hide()
	if _return_snapshot != null and _return_snapshot.instance_id == instance_id:
		_return_snapshot = null
		panel.back_button.hide()

func _slot_hovered(camp: int, column: int, row: int) -> void:
	_hovered_slot = Vector3i(camp,column,row)

func _slot_unhovered(camp: int, column: int, row: int) -> void:
	if _hovered_slot == Vector3i(camp,column,row):
		_hovered_slot = Vector3i(-1,-1,-1)

func _slot_selected(camp: int, column: int, row: int) -> void:
	var instance_id: StringName = _slots.get(Vector3i(camp,column,row), &"")
	if not instance_id.is_empty():
		open(instance_id)

func _process(_delta: float) -> void:
	for index: int in _hand_sources.keys():
		if index >= _fan.get_child_count() or (_fan.get_child(index) as CardView).get_model() != _hand_sources[index]:
			_hand_sources.erase(index)
			provider.erase(StringName("hand_%d" % index))
	# Board removal/replacement is checked against the actual token instance.
	for identity: Vector3i in _slots.keys():
		var token: CreatureToken = _screen.call("get_creature_token", identity) as CreatureToken
		var instance_id: StringName = _slots[identity]
		if token == null or token.get_view_model() == null or token.get_view_model().instance_id != instance_id:
			_slots.erase(identity)
			provider.erase(instance_id)
	if panel.visible:
		tooltip.hide()
		return
	var subject_id: StringName = _slots.get(_hovered_slot, &"")
	if _fan.get_hovered_index() >= 0:
		var index: int = _fan.get_hovered_index()
		var card: CardView = _fan.get_child(index) as CardView
		if card != null:
			subject_id = StringName("hand_%d" % index)
			var text: String = card.get_model().title + "\n" + card.get_model().rules
			tooltip.present(text, get_local_mouse_position(), size)
			hovered_id = subject_id
			return
	var snapshot: InspectionSnapshot = provider.resolve(subject_id)
	if snapshot == null:
		hovered_id = &""
		tooltip.hide()
		return
	if hovered_id != subject_id:
		print("INSPECTION_TOOLTIP ", subject_id)
	hovered_id = subject_id
	_tooltip_duration = snapshot.duration_signature()
	tooltip.present(snapshot.tooltip_text(), get_local_mouse_position(), size)

