extends MenuScreen

## «Мои уровни» — заглушка, пока нет редактора уровней: на живом фоне значок,
## «Скоро», бейдж «В разработке» и пояснение. Строки появляются по очереди пружиной.

## Значок экрана (как на кнопке главного меню)
const ICON: StringName = &"pencil-ruler"
## Размер значка, px
const ICON_SIZE: float = UiTokens.ROUND_LARGE / 2.0

@onready var header: ScreenHeader = %Header
@onready var _lines: VBoxContainer = %Lines
@onready var _icon: TextureRect = %Icon
@onready var _margin: MarginContainer = $Margin


func _ready() -> void:
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_margin.add_theme_constant_override(side, UiTokens.SPACE_4)
	_lines.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_icon.texture = load(UiTokens.ICON_DIR + ICON + ".svg")
	_icon.custom_minimum_size = Vector2.ONE * ICON_SIZE
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_icon.modulate = UiTokens.PRIMARY_DARK
	header.back_pressed.connect(go_back)
	header.back_button.grab_focus()
	_appear.call_deferred()


## Строки появляются по очереди (после раскладки: пружина — от центра строки)
func _appear() -> void:
	UiMotion.pop_in_each(create_tween().set_parallel(true), _lines.get_children(), UiTokens.STAGGER * 2.0)
