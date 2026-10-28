extends Control

## Заставка: лого команды shertwg и название игры. Первая сцена игры.
## Через show_time секунд, по касанию, клику или клавише — главное меню.
## Кнопка «назад» на телефоне тоже просто пропускает заставку.

## Сколько секунд показывать заставку
@export var show_time: float = 1.5
## Сколько секунд проявляется картинка
@export var fade_time: float = 0.3
## Куда дальше
@export_file("*.tscn") var next_scene: String = "res://ui/menus/main_menu.tscn"

# Уже уходим: касание и таймер могут сработать оба
var _leaving: bool = false

@onready var _content: Control = $Center


func _ready() -> void:
	# «Назад» решают экраны игры сами (в главном меню — выход)
	get_tree().set_quit_on_go_back(false)
	_content.modulate.a = 0.0
	create_tween().tween_property(_content, "modulate:a", 1.0, fade_time)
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
	GameState.go_to_scene(next_scene)
