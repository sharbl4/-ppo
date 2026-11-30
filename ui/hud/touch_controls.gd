extends CanvasLayer

## Размещает стик и A/B с учётом размера, прозрачности и режима для левши.

const MARGIN: float = UiTokens.TOUCH_MARGIN
## Ширина и высота стика
const HEIGHT: float = UiTokens.TOUCH_HEIGHT
var _story_actions: HFlowContainer
var _primary: GameButton
var _secondary: Array = []
var _touch_scale: float = 1.0

@onready var stick: TouchStick = $LeftCorner
@onready var actions: Control = $RightCorner
@onready var _jump: TouchScreenButton = $RightCorner/Jump


func _ready() -> void:
	Settings.changed.connect(_apply_settings)
	visibility_changed.connect(_on_visibility_changed)
	$RightCorner/ActionA.pressed.connect(_activate.bind(true))
	$RightCorner/ActionB.pressed.connect(_activate.bind(false))
	# Сразу и при повороте или смене окна: углы — с учётом выреза
	SafeArea.watch(self, _apply_settings)


func _on_visibility_changed() -> void:
	if not visible:
		_reset_input()
	_fit_story_actions()


func set_movement_visible(value: bool) -> void:
	stick.visible = value
	_update_jump_visibility()
	_fit_story_actions()


func set_actions_visible(value: bool) -> void:
	actions.visible = value
	_fit_story_actions()


func _notification(what: int) -> void:
	if is_node_ready() and what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_PAUSED,
			NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_reset_input()


func _reset_input() -> void:
	stick.reset()
	for button: TouchScreenButton in actions.get_children():
		if button.visible:
			button.hide()
			button.show()


func _apply_settings() -> void:
	_update_jump_visibility()
	var left_handed: bool = Settings.left_handed
	var insets: Vector4 = SafeArea.viewport_insets(get_viewport())
	var available: float = get_viewport().get_visible_rect().size.x - insets.x - insets.z
	var controls_width: float = HEIGHT + UiTokens.TOUCH_ACTIONS_SIZE.x
	_touch_scale = minf(Settings.touch_scale * UiTokens.TOUCH_SCALE_BOOST,
		maxf(0.0, available - MARGIN * 3.0) / controls_width)
	var previous: Transform2D = stick.get_global_transform_with_canvas()
	_place(stick, Vector2.ONE * HEIGHT, not left_handed, insets)
	_place(actions, UiTokens.TOUCH_ACTIONS_SIZE, left_handed, insets)
	if not previous.is_equal_approx(stick.get_global_transform_with_canvas()):
		_reset_input()
	_fit_story_actions()


func _update_jump_visibility() -> void:
	_jump.visible = stick.visible and Settings.separate_jump_button


func bind_story_actions(buttons: HFlowContainer, primary: GameButton, secondary: Array = []) -> void:
	_story_actions = buttons
	_primary = primary
	_secondary = secondary
	buttons.grow_vertical = Control.GROW_DIRECTION_BEGIN
	buttons.minimum_size_changed.connect(_fit_story_actions)
	for button: Control in buttons.get_children():
		if button is GameButton and (button == _primary or button in _secondary):
			button.mouse_filter = Control.MOUSE_FILTER_STOP
			button.size_preset = GameButton.Size.ACTION_HINT
			button.add_theme_constant_override(&"h_separation", 5)
			for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
				var face := button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
				if face == null:
					continue
				face.content_margin_left = 8.0
				face.content_margin_right = 8.0
				face.content_margin_top = 4.0
				face.content_margin_bottom = 4.0
				face.border_width_bottom = mini(face.border_width_bottom, 4)
				button.add_theme_stylebox_override(state, face)
			button.icon_name = &"action-a" if button == _primary else &"action-b"
			# Цвет значка берём из SVG, без тонировки темы кнопок.
			for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
				button.add_theme_color_override("icon_%s_color" % state, Color.WHITE)
		button.visibility_changed.connect(_fit_story_actions)
		button.minimum_size_changed.connect(_fit_story_actions)
	_fit_story_actions()


func _activate(primary: bool) -> void:
	if get_tree().paused:
		return
	var candidates: Array = [_primary] if primary else _secondary
	for button: GameButton in candidates:
		if is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			return


func _fit_story_actions() -> void:
	if not is_instance_valid(_story_actions):
		return
	var insets: Vector4 = SafeArea.viewport_insets(get_viewport())
	var left: float = insets.x + MARGIN
	var right: float = insets.z + MARGIN
	var bottom: float = insets.w + 10.0
	var view_width: float = get_viewport().get_visible_rect().size.x
	if visible:
		var separation: int = _story_actions.get_theme_constant(&"h_separation")
		var row_width: float = -separation
		for button: Control in _story_actions.get_children():
			if button.visible:
				row_width += button.get_combined_minimum_size().x + separation
		var stick_span: float = HEIGHT * _touch_scale if stick.visible else 0.0
		var actions_span: float = UiTokens.TOUCH_ACTIONS_SIZE.x * _touch_scale if actions.visible else 0.0
		var left_pad: float = actions_span if Settings.left_handed else stick_span
		var right_pad: float = stick_span if Settings.left_handed else actions_span
		var gap: float = 8.0
		if row_width <= view_width - left - right - left_pad - right_pad - gap * 2.0:
			left += left_pad + gap
			right += right_pad + gap
		else:
			bottom = insets.w + MARGIN + maxf(HEIGHT * _touch_scale if stick.visible else 0.0,
				UiTokens.TOUCH_ACTIONS_SIZE.y * _touch_scale if actions.visible else 0.0) + gap
	_story_actions.offset_left = left
	_story_actions.offset_right = -right
	_story_actions.offset_bottom = -bottom
	_story_actions.offset_top = -bottom - maxf(30.0, _story_actions.get_combined_minimum_size().y)


func _place(corner: Control, corner_size: Vector2, on_left: bool, insets: Vector4) -> void:
	var side: float = 0.0 if on_left else 1.0
	var edge_inset: float = insets.x if on_left else insets.z
	corner.anchor_left = side
	corner.anchor_right = side
	corner.anchor_top = 1.0
	corner.anchor_bottom = 1.0
	if on_left:
		corner.offset_left = MARGIN + edge_inset
		corner.offset_right = MARGIN + edge_inset + corner_size.x
	else:
		corner.offset_left = -MARGIN - edge_inset - corner_size.x
		corner.offset_right = -MARGIN - edge_inset
	corner.offset_top = -MARGIN - insets.w - corner_size.y
	corner.offset_bottom = -MARGIN - insets.w
	# Растём от угла экрана, а не от середины
	corner.pivot_offset = Vector2(0.0 if on_left else corner_size.x, corner_size.y)
	corner.scale = Vector2.ONE * maxf(_touch_scale, 0.001)
	corner.modulate.a = Settings.touch_opacity
