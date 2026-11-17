extends CanvasLayer

## Сенсорные кнопки подстраиваются под настройки: размер (Settings.touch_scale),
## непрозрачность (touch_opacity) и режим для левши (left_handed): стрелки справа,
## прыжок слева. Меняются сразу, даже на паузе (сигнал settings_changed).
## Зона касания TouchScreenButton масштабируется вместе с кнопкой.

## Отступ от края экрана
const MARGIN: float = UiTokens.TOUCH_MARGIN
## Высота угла с кнопками
const HEIGHT: float = UiTokens.TOUCH_HEIGHT
## Дополнительный отступ под увеличенную область касания прыжка из сцены.
const JUMP_HIT_OVERHANG: float = 12.0
var _story_actions: HFlowContainer

# Стрелки «влево-вправо» и прыжок — каждый в своём углу
@onready var arrows: Control = $LeftCorner
@onready var jump: Control = $RightCorner
# Ширина углов из сцены
@onready var _arrows_width: float = arrows.offset_right - arrows.offset_left
@onready var _jump_width: float = jump.offset_right - jump.offset_left


func _ready() -> void:
	Settings.changed.connect(_apply_settings)
	visibility_changed.connect(_fit_story_actions)
	# Сразу и при повороте или смене окна: углы — с учётом выреза
	SafeArea.watch(self, _apply_settings)


func _apply_settings() -> void:
	var left_handed: bool = Settings.left_handed
	var insets: Vector4 = SafeArea.viewport_insets(get_viewport())
	_place(arrows, _arrows_width, not left_handed, insets)
	_place(jump, _jump_width, left_handed, insets)
	_fit_story_actions()


func bind_story_actions(buttons: HFlowContainer) -> void:
	_story_actions = buttons
	buttons.grow_vertical = Control.GROW_DIRECTION_BEGIN
	buttons.minimum_size_changed.connect(_fit_story_actions)
	for button: Control in buttons.get_children():
		button.visibility_changed.connect(_fit_story_actions)
		button.minimum_size_changed.connect(_fit_story_actions)
	_fit_story_actions()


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
		var arrows_span: float = _arrows_width * Settings.touch_scale
		var jump_span: float = (_jump_width + JUMP_HIT_OVERHANG) * Settings.touch_scale
		var left_pad: float = jump_span if Settings.left_handed else arrows_span
		var right_pad: float = arrows_span if Settings.left_handed else jump_span
		var gap: float = 8.0
		if row_width <= view_width - left - right - left_pad - right_pad - gap * 2.0:
			left += left_pad + gap
			right += right_pad + gap
		else:
			bottom = insets.w + MARGIN + (HEIGHT + JUMP_HIT_OVERHANG) * Settings.touch_scale + gap
	_story_actions.offset_left = left
	_story_actions.offset_right = -right
	_story_actions.offset_bottom = -bottom
	_story_actions.offset_top = -bottom - maxf(44.0, _story_actions.get_combined_minimum_size().y)


## Поставить угол с кнопками в нижний левый или правый угол экрана
func _place(corner: Control, width: float, on_left: bool, insets: Vector4) -> void:
	var side: float = 0.0 if on_left else 1.0
	var edge_inset: float = insets.x if on_left else insets.z
	corner.anchor_left = side
	corner.anchor_right = side
	corner.anchor_top = 1.0
	corner.anchor_bottom = 1.0
	if on_left:
		corner.offset_left = MARGIN + edge_inset
		corner.offset_right = MARGIN + edge_inset + width
	else:
		corner.offset_left = -MARGIN - edge_inset - width
		corner.offset_right = -MARGIN - edge_inset
	corner.offset_top = -MARGIN - insets.w - HEIGHT
	corner.offset_bottom = -MARGIN - insets.w
	# Растём от угла экрана, а не от середины
	corner.pivot_offset = Vector2(0.0 if on_left else width, HEIGHT)
	corner.scale = Vector2.ONE * Settings.touch_scale
	corner.modulate.a = Settings.touch_opacity
