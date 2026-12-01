class_name TacticalTooltip
extends PanelContainer
const ENTRANCE_SECONDS: float = 0.08
var text_label: Label
var _transition: Tween

func _init() -> void:
	theme = UIDesignTokens.THEME
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var surface: StyleBoxFlat = StyleBoxFlat.new()
	surface.bg_color = Color("#101a29")
	surface.border_color = UIDesignTokens.color_token(&"accent").darkened(0.3)
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(8)
	surface.set_content_margin_all(16)
	add_theme_stylebox_override(&"panel", surface)
	text_label = Label.new()
	text_label.add_theme_font_size_override(&"font_size", 22)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size.x = 360
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(text_label)
	hide()

static func safe_position(pointer: Vector2, tooltip_size: Vector2, viewport_size: Vector2) -> Vector2:
	var position: Vector2 = pointer + Vector2(24, 24)
	if position.x + tooltip_size.x > viewport_size.x - 12:
		position.x = pointer.x - tooltip_size.x - 24
	if position.y + tooltip_size.y > viewport_size.y - 12:
		position.y = pointer.y - tooltip_size.y - 24
	return position.clamp(Vector2(12,12), (viewport_size-tooltip_size-Vector2(12,12)).max(Vector2(12,12)))

func present(text: String, pointer: Vector2, viewport_size: Vector2) -> void:
	var entering: bool = not visible
	text_label.text = text
	size = get_combined_minimum_size()
	position = safe_position(pointer, size, viewport_size)
	show()
	if entering and is_inside_tree():
		if _transition != null:
			_transition.kill()
		modulate.a = 0.0
		_transition = create_tween()
		_transition.tween_property(self, "modulate:a", 1.0, ENTRANCE_SECONDS)

func pulse_duration() -> void:
	if _transition != null:
		_transition.kill()
	modulate = Color(1.12, 1.08, 0.88)
	_transition = create_tween()
	_transition.tween_property(self, "modulate", Color.WHITE, 0.3)

