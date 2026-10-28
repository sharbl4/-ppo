@tool
class_name IconButton
extends GameButton

## Квадратная кнопка только с иконкой (пауза, закрыть, звук…), по умолчанию прозрачная.
## Зона касания — не меньше UiTokens.TOUCH_MIN. Подпись для доступности — tooltip_text
## (на ПК видна при наведении). Отклик, звук и вибрация — как у GameButton.


func _init() -> void:
	super()
	variant = Variant.GHOST


func _apply_size() -> void:
	custom_minimum_size = Vector2(UiTokens.TOUCH_MIN, UiTokens.TOUCH_MIN)
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_constant_override(&"icon_max_width", UiTokens.ICON_SIZE)
