extends Control

signal closed

const MAP: Texture2D = preload("res://assets/ui/story/neftyaniki_route.png")
const FACE: Font = preload("res://assets/fonts/RussoOne-Regular.ttf")
const THEME: Theme = preload("res://ui/theme/game_theme.tres")
const ROUTE = preload("res://levels/story/neftyaniki_route.gd")

var leg_title: String
var objective: String
var next_legs: PackedStringArray
var step: int
var total: int
var _margin: MarginContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.12, 0.16, 0.18, 0.78)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin = MarginContainer.new()
	add_child(_margin)
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel: PanelContainer = PanelContainer.new()
	var sheet: StyleBoxFlat = StyleBoxFlat.new()
	sheet.bg_color = Color("f1f2e9")
	sheet.set_corner_radius_all(13)
	sheet.set_border_width_all(2)
	sheet.border_color = Color("6a8792")
	panel.add_theme_stylebox_override(&"panel", sheet)
	_margin.add_child(panel)
	var inner: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		inner.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(inner)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	inner.add_child(row)
	var map: TextureRect = TextureRect.new()
	map.texture = MAP
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.size_flags_stretch_ratio = 1.35
	row.add_child(map)
	map.draw.connect(_draw_marker.bind(map))
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 5)
	row.add_child(column)
	column.add_child(_line("МАРШРУТ  •  %d / %d" % [step, total], 10, Color("4e6573")))
	column.add_child(_line(leg_title, 15, Color("263e49")))
	column.add_child(_line(objective, 11, Color("3d4a50")))
	var following: String = "\n".join(next_legs)
	column.add_child(_line(("ДАЛЬШЕ\n" + following) if not following.is_empty() else "ФИНИШ · 4-Й ЭТАЖ",
		9, Color("4f6670")))
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	var close: GameButton = GameButton.new()
	close.theme = THEME
	close.variant = GameButton.Variant.SECONDARY
	close.size_preset = GameButton.Size.SMALL
	close.text = "Закрыть" if OS.has_feature("mobile") else "Закрыть · Q"
	close.pressed.connect(func() -> void: closed.emit())
	column.add_child(_line("© OpenStreetMap contributors · ODbL", 9, Color("4f6670")))
	column.add_child(close)
	close.grab_focus()
	SafeArea.watch(self, _fit_to_view)


func _line(value: String, points: int, ink: Color) -> Label:
	var copy: Label = Label.new()
	copy.text = value
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_theme_font_override(&"font", FACE)
	copy.add_theme_font_size_override(&"font_size", points)
	copy.add_theme_color_override(&"font_color", ink)
	return copy


func _fit_to_view() -> void:
	var safe: Vector4 = SafeArea.viewport_insets(get_viewport())
	_margin.offset_left = safe.x + 26
	_margin.offset_right = -safe.z - 26
	_margin.offset_top = safe.y + 46
	_margin.offset_bottom = -safe.w - 26


func _draw_marker(map: TextureRect) -> void:
	var picture: Vector2 = MAP.get_size()
	var scale_factor: float = minf(map.size.x / picture.x, map.size.y / picture.y)
	var shown: Vector2 = picture * scale_factor
	var at: Vector2 = (map.size - shown) * 0.5 + ROUTE.marker(step - 1) * shown
	map.draw_circle(at, 6, Color.WHITE)
	map.draw_circle(at, 4, Color("176473"))
	map.draw_circle(at, 1.5, Color("f3ce6a"))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_Q:
		get_viewport().set_input_as_handled()
		closed.emit()
