@tool
class_name ScreenHeader
extends HBoxContainer

## Шапка экрана: слева кнопка «Назад» (звук SOUND_BACK), заголовок экрана, справа —
## слот Slot для своего (кошелёк, кнопка). Нажали «Назад» — сигнал back_pressed;
## экран обычно подключает его к своему go_back() (как Escape и «назад» телефона).

## Нажата кнопка «Назад»
signal back_pressed

## Заголовок экрана
@export var title: String = "":
	set(value):
		title = value
		if is_node_ready():
			_title_label.text = value
## Показывать ли кнопку «Назад»
@export var show_back: bool = true:
	set(value):
		show_back = value
		if is_node_ready():
			back_button.visible = value

@onready var back_button: GameButton = $BackButton
## Слот справа: сюда экран кладёт свои элементы
@onready var slot: HBoxContainer = $Slot
@onready var _title_label: Label = $Title


func _ready() -> void:
	add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	_title_label.text = title
	back_button.visible = show_back
	if not Engine.is_editor_hint():
		back_button.pressed.connect(back_pressed.emit)
