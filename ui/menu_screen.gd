class_name MenuScreen
extends Control

# Общее для экранов меню (выбор уровня, настройки, авторы…):
# Escape и кнопка «назад» на телефоне вызывают go_back(), как кнопка «Назад».
# По умолчанию «Назад» — в главное меню. Экран может открыться поверх другого
# (настройки поверх паузы) — тогда overlay = true и «Назад» просто его закрывает.
# Пока экран открыт, «назад» на телефоне не закрывает игру: решает go_back().

## Экран закрылся (только если открыт поверх другого)
signal closed

const MAIN_MENU: String = "res://ui/main_menu.tscn"

## Открыт поверх другого экрана: «Назад» закрывает его, а не ведёт в меню
var overlay: bool = false
# Как «назад» работал до этого экрана — вернём, когда уйдём
var quit_on_go_back_before: bool = true


func _enter_tree() -> void:
	quit_on_go_back_before = get_tree().is_quit_on_go_back()
	get_tree().set_quit_on_go_back(false)


func _exit_tree() -> void:
	get_tree().set_quit_on_go_back(quit_on_go_back_before)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()


## «Назад». Экраны могут заменить: главное меню закрывает игру
func go_back() -> void:
	if overlay:
		closed.emit()
		queue_free()
	else:
		GameState.go_to_scene(MAIN_MENU)
