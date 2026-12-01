class_name InspectorPanel
extends PanelContainer
signal close_requested()
signal attachment_requested(source_id: StringName, card: CardPresentationModel)
const TOKENS: GDScript = preload("res://scripts/presentation/ui_design_tokens.gd")
var card_view: CardView
var rows: VBoxContainer
var scroll: ScrollContainer
var title: Label
var close_button: Button
var refresh_button: Button
var back_button: Button
var _card_host: Control
var _snapshot: InspectionSnapshot
var _pulse: Tween
var duration_feedback_count: int = 0
var preview_updates_enabled: bool = false
var attachment_buttons: Dictionary[StringName, Button] = {}

func _init() -> void:
	theme = TOKENS.THEME
	mouse_filter = Control.MOUSE_FILTER_STOP
	var surface: StyleBoxFlat = StyleBoxFlat.new()
	surface.bg_color = Color("#101a29")
	surface.border_color = TOKENS.color_token(&"accent").darkened(0.3)
	surface.set_border_width_all(2)
	surface.set_corner_radius_all(12)
	surface.set_content_margin_all(22)
	add_theme_stylebox_override(&"panel", surface)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 18)
	add_child(column)
	var header: HBoxContainer = HBoxContainer.new()
	column.add_child(header)
	title = _label("", 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	back_button = Button.new()
	back_button.text = "Back"
	back_button.hide()
	header.add_child(back_button)
	refresh_button = Button.new()
	refresh_button.text = "Update preview"
	refresh_button.hide()
	header.add_child(refresh_button)
	close_button = Button.new()
	close_button.text = "Close  ·  Esc"
	close_button.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_button)
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 28)
	column.add_child(body)
	_card_host = Control.new()
	_card_host.custom_minimum_size = Vector2(414, 552)
	body.add_child(_card_host)
	card_view = CardView.new()
	_card_host.add_child(card_view)
	scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override(&"separation", 14)
	scroll.add_child(rows)
	resized.connect(_layout_card)
	hide()

func _label(text: String, points: int = 24) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", points)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _layout_card() -> void:
	var height: float = minf(600.0, maxf(260.0, size.y - 130.0))
	_card_host.custom_minimum_size = Vector2(height * 0.75, height)
	card_view.scale = Vector2.ONE * height / 1448.0

func fit_to_viewport(viewport_size: Vector2) -> void:
	var factor: float = minf(viewport_size.x / 1920.0, viewport_size.y / 1080.0)
	size = Vector2(1040, 900) * factor
	position = (viewport_size - Vector2(1920,1080) * factor) * 0.5 + Vector2(580,90) * factor
	_layout_card()

func _section(heading: String, text: String) -> void:
	var label: Label = _label(heading, 26)
	label.add_theme_color_override(&"font_color", TOKENS.color_token(&"accent"))
	rows.add_child(label)
	if not text.is_empty():
		rows.add_child(_label(text))
	var line: HSeparator = HSeparator.new()
	rows.add_child(line)

func present(snapshot: InspectionSnapshot) -> bool:
	if snapshot == null or not snapshot.is_valid():
		return false
	var printed_candidate: CardView = CardView.new()
	_card_host.add_child(printed_candidate)
	if printed_candidate.apply_model(snapshot.printed.snapshot()) != OK:
		_card_host.remove_child(printed_candidate)
		printed_candidate.free()
		return false
	card_view.free()
	card_view = printed_candidate
	var changed_duration: bool = _snapshot != null and _snapshot.instance_id == snapshot.instance_id and _snapshot.duration_signature() != snapshot.duration_signature()
	_snapshot = snapshot.copy()
	attachment_buttons.clear()
	refresh_button.visible = preview_updates_enabled and snapshot.creature != null
	for child: Node in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	title.text = snapshot.printed.title
	if snapshot.creature != null:
		var live: InspectionSnapshot.Creature = snapshot.creature
		_section("Current tactical values", "Attack %d   Health %d / %d\nArmor %d   Shield %d" % [live.attack.effective, live.current_health, live.maximum_health.effective, live.armor.effective, live.shield.effective])
		_attribute(live.attack)
		_section("Health  %d / %d" % [live.current_health, live.maximum_health.effective], "Printed maximum %d · Wounds %d" % [live.maximum_health.printed, live.wounds])
		_attribute(live.maximum_health)
		_attribute(live.armor)
		_attribute(live.shield)
		_section("Creature equipment", "")
		for kind: CardPresentationModel.EquipmentKind in [CardPresentationModel.EquipmentKind.WEAPON, CardPresentationModel.EquipmentKind.PROTECTION]:
			var item: InspectionSnapshot.Attachment = null
			for candidate: InspectionSnapshot.Attachment in live.attachments:
				if candidate.kind == kind:
					item = candidate
			var kind_name: String = "Weapon" if kind == CardPresentationModel.EquipmentKind.WEAPON else "Protection"
			if item == null or item.card == null:
				rows.add_child(_label(kind_name + " · Empty"))
			else:
				var button: Button = Button.new()
				button.text = kind_name + " · " + item.card.title
				attachment_buttons[item.source_id] = button
				button.pressed.connect(func() -> void: attachment_requested.emit(item.source_id, item.card.snapshot()))
				rows.add_child(button)
				rows.add_child(_label(item.card.rules + "\nSource " + String(item.source_id)))
		_section("Active effects  ·  %d" % live.statuses.size(), "")
		for status: InspectionSnapshot.Status in live.statuses:
			_section(status.name + (" ×%d" % status.stacks if status.stacks > 1 else ""),
				"%s\n%s\n%s · %s" % [status.explanation, status.duration.label(), status.source_name, status.source_id])
	else:
		_section("Category", snapshot.printed.equipment_label() if snapshot.printed.category == CardContentOverlay.Category.EQUIPMENT else "Spell")
	for detail: InspectionSnapshot.Detail in snapshot.details:
		_section(detail.heading, detail.text)
	if changed_duration and is_inside_tree():
		duration_feedback_count += 1
		if _pulse != null:
			_pulse.kill()
		rows.modulate = Color(1.15, 1.1, 0.85)
		_pulse = create_tween()
		_pulse.tween_property(rows, "modulate", Color.WHITE, 0.3)
	show()
	_layout_card()
	return true

func _attribute(attribute: InspectionSnapshot.Attribute) -> void:
	var text: String = "Printed %d" % attribute.printed
	for modifier: InspectionSnapshot.Modifier in attribute.modifiers:
		text += "\n%s  %s  → %d\n%s · Source %s\n%s" % [modifier.source_name, "%+d" % modifier.resolved_change, modifier.after, attribute.name, modifier.source_id, modifier.duration.label()]
	_section("%s  %d" % [attribute.name, attribute.effective], text)

