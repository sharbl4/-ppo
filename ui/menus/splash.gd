extends Control

## Заставка: лого команды shertwg и название игры на живом фоне. Первая сцена игры.
## Строки появляются по очереди с пружиной (UiMotion.pop_in). Через show_time секунд,
## по касанию, клику или клавише — главное меню. «Назад» телефона тоже пропускает заставку.

## Сколько секунд показывать заставку
@export var show_time: float = 1.5
## Куда дальше
@export_file("*.tscn") var next_scene: String = "res://ui/menus/main_menu.tscn"

# Уже уходим: касание и таймер могут сработать оба
var _leaving: bool = false

@onready var _lines: VBoxContainer = $Center/Lines


func _ready() -> void:
	# «Назад» решают экраны игры сами (в главном меню — выход)
	get_tree().set_quit_on_go_back(false)
	_lines.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	# Ждём кадр: контейнер раскладывает строки, без этого центр пружины — в углу.
	# Пока ждём, строк не видно
	_lines.modulate.a = 0.0
	await get_tree().process_frame
	_lines.modulate.a = 1.0
	UiMotion.pop_in_each(create_tween().set_parallel(true), _lines.get_children(), UiTokens.DURATION_FAST)
	get_tree().create_timer(show_time).timeout.connect(_leave)


func _input(event: InputEvent) -> void:
	var pressed: bool = false
	if event is InputEventKey:
		pressed = event.pressed and not event.echo
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		pressed = event.pressed
	if pressed:
		get_viewport().set_input_as_handled()
		_leave()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_leave()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	if next_scene == UiRouter.MAIN_MENU:
		UiRouter.go_from_splash($Center/Lines/Title, $Background)
	else:
		GameState.go_to_scene(next_scene)
