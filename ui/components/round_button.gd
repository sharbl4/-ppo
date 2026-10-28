@tool
class_name RoundButton
extends GameButton

## Круглая кнопка в духе Geometry Dash: большая «Играть» по центру меню (LARGE)
## и маленькие круглые с иконкой (SMALL). Всё остальное — как у GameButton:
## варианты, звук, вибрация, пружина. Текста обычно нет — подпись кладут под кнопку
## отдельной надписью (LabelCaption), чтобы круг оставался кругом.

enum Diameter { SMALL, LARGE }

## Размер круга: SMALL — UiTokens.ROUND_SMALL, LARGE — UiTokens.ROUND_LARGE
@export var diameter: Diameter = Diameter.LARGE:
	set(value):
		diameter = value
		_restyle()


func _style_prefix() -> String:
	return "ButtonRound"


func _apply_size() -> void:
	var side: int = UiTokens.ROUND_LARGE if diameter == Diameter.LARGE else UiTokens.ROUND_SMALL
	custom_minimum_size = Vector2(side, side)
	var icon_side: int = UiTokens.ICON_SIZE_LARGE if diameter == Diameter.LARGE else UiTokens.ICON_SIZE
	add_theme_constant_override(&"icon_max_width", icon_side)
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_font_size_override(&"font_size",
			UiTokens.FONT_SUBTITLE if diameter == Diameter.LARGE else UiTokens.FONT_BODY_SIZE)
