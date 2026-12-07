extends MenuScreen

## Авторы: на живом фоне карточка с титрами — команда, кто что делал, вуз и лицензия
## Godot. Строки появляются по очереди пружиной (UiMotion.pop_in), «Меньше анимаций» —
## только проявляются.

@onready var header: ScreenHeader = %Header
@onready var _lines: VBoxContainer = %Lines
@onready var _people: HBoxContainer = %People
@onready var _margin: MarginContainer = $Margin


func _ready() -> void:
	Sfx.music.zone(self, &"menu")
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_margin.add_theme_constant_override(side, UiTokens.SPACE_4)
	_lines.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_people.add_theme_constant_override(&"separation", UiTokens.SPACE_6)
	add_jvcr_links(_lines)
	header.back_pressed.connect(go_back)
	header.back_button.grab_focus()
	_appear.call_deferred()


## Строки титров появляются по очереди (после раскладки: пружина — от центра строки)
func _appear() -> void:
	UiMotion.pop_in_each(create_tween().set_parallel(true), _lines.get_children(), UiTokens.STAGGER * 2.0)
