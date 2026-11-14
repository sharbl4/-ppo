@tool
class_name Badge
extends PanelContainer

## Значок-пилюля: «Новое», «Надето», «Скоро», «Рекорд», «−5». Тон — цвет роли:
## PRIMARY и DANGER (красный, светлый текст), GOLD (жетоны, рекорд),
## WARNING (скоро, кончается), NEUTRAL (серебристый, второстепенное).
## Можно с иконкой слева (icon_name из assets/ui/icons).

enum Tone { PRIMARY, GOLD, DANGER, WARNING, NEUTRAL }

## Вариация темы по тону
const TONE_STYLE: Dictionary = {
	Tone.PRIMARY: &"Badge",
	Tone.GOLD: &"BadgeGold",
	Tone.DANGER: &"BadgeDanger",
	Tone.WARNING: &"BadgeWarning",
	Tone.NEUTRAL: &"BadgeNeutral",
}

## Надпись
@export var text: String = "":
	set(value):
		text = value
		_restyle()
@export var tone: Tone = Tone.PRIMARY:
	set(value):
		tone = value
		_restyle()
## Иконка слева — имя файла из assets/ui/icons без .svg. Пусто — без иконки
@export var icon_name: StringName = &"":
	set(value):
		icon_name = value
		_restyle()

var _label: Label
var _icon: TextureRect


func _init() -> void:
	custom_minimum_size.y = UiTokens.BADGE_HEIGHT
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	add_child(row)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2.ONE * UiTokens.FONT_CAPTION
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	row.add_child(_icon)
	_label = Label.new()
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.size_flags_vertical = Control.SIZE_FILL
	row.add_child(_label)
	_restyle()


func _restyle() -> void:
	if _label == null:
		return
	theme_type_variation = TONE_STYLE[tone]
	var on_dark: bool = tone in [Tone.PRIMARY, Tone.DANGER]
	_label.theme_type_variation = &"LabelBadgeOnDark" if on_dark else &"LabelBadge"
	_label.text = text
	# Иконки белые: на светлых тонах красим в ink, как текст
	_icon.modulate = UiTokens.WHITE if on_dark else UiTokens.INK
	_icon.texture = load(UiTokens.ICON_DIR + icon_name + ".svg") if icon_name != &"" else null
	_icon.visible = icon_name != &""
