extends CanvasLayer

## Сенсорные кнопки подстраиваются под настройки: размер (Settings.touch_scale),
## непрозрачность (touch_opacity) и режим для левши (left_handed): стрелки справа,
## прыжок слева. Меняются сразу, даже на паузе (сигнал settings_changed).
## Зона касания TouchScreenButton масштабируется вместе с кнопкой.

## Отступ от края экрана
const MARGIN: float = UiTokens.TOUCH_MARGIN
## Высота угла с кнопками
const HEIGHT: float = UiTokens.TOUCH_HEIGHT

# Стрелки «влево-вправо» и прыжок — каждый в своём углу
@onready var arrows: Control = $LeftCorner
@onready var jump: Control = $RightCorner
# Ширина углов из сцены
@onready var _arrows_width: float = arrows.offset_right - arrows.offset_left
@onready var _jump_width: float = jump.offset_right - jump.offset_left


func _ready() -> void:
	Settings.changed.connect(_apply_settings)
	# Сразу и при повороте или смене окна: углы — с учётом выреза
	SafeArea.watch(self, _apply_settings)


func _apply_settings() -> void:
	var left_handed: bool = Settings.left_handed
	var insets: Vector4 = SafeArea.viewport_insets(get_viewport())
	_place(arrows, _arrows_width, not left_handed, insets)
	_place(jump, _jump_width, left_handed, insets)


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
