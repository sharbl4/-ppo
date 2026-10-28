class_name MenuScreen
extends Control

## Общее для экранов меню (выбор уровня, настройки, авторы…):
## - Escape — cancel_pressed(), кнопка «назад» на телефоне — go_back().
##   Обычно это одно и то же — «Назад»: в главное меню. Экран может открыться поверх
##   другого (настройки поверх паузы) — тогда overlay = true и «Назад» его закрывает.
##   Пока экран открыт, «назад» на телефоне не закрывает игру: решает go_back().
## - Рамка фокуса видна, только если последний ввод был с клавиатуры (стрелки, Tab,
##   Enter) или пульта. Касание и мышь её прячут. Режим общий для всех экранов.
##   Экраны, которые не MenuScreen (пауза, проигрыш), зовут note_input() и
##   apply_focus_frame() сами.
## - confirm() — окно «Да / Отмена» с крупными кнопками, фокус на «Отмена».

## Экран закрылся (только если открыт поверх другого)
signal closed

const MAIN_MENU: String = "res://ui/menus/main_menu.tscn"
const MENU_THEME: Theme = preload("res://ui/theme/menu_theme.tres")
## Действия клавиатуры и пульта, после которых показываем рамку фокуса
const KEYBOARD_ACTIONS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right",
		&"ui_focus_next", &"ui_focus_prev", &"ui_accept"]

## Последний ввод был с клавиатуры или пульта — рамка фокуса видна
static var keyboard_used: bool = false
# Та же тема, но без рамок фокуса (собирается при первой надобности)
static var theme_without_focus: Theme = null

## Открыт поверх другого экрана: «Назад» закрывает его, а не ведёт в меню
var overlay: bool = false
# Как «назад» работал до этого экрана — вернём, когда уйдём
var quit_on_go_back_before: bool = true


func _enter_tree() -> void:
	quit_on_go_back_before = get_tree().is_quit_on_go_back()
	get_tree().set_quit_on_go_back(false)
	apply_focus_frame(self)


func _input(event: InputEvent) -> void:
	if note_input(event):
		apply_focus_frame(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel_pressed()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()


func _exit_tree() -> void:
	get_tree().set_quit_on_go_back(quit_on_go_back_before)


## Escape. Обычно — как «Назад»; главное меню вместо этого спрашивает, выйти ли
func cancel_pressed() -> void:
	go_back()


## «Назад» (кнопка на экране и «назад» телефона). Главное меню закрывает игру
func go_back() -> void:
	if overlay:
		closed.emit()
		queue_free()
	else:
		GameState.go_to_scene(MAIN_MENU)


## Окно подтверждения: заголовок, текст, кнопка «Да» с надписью ok_text и «Отмена».
## Фокус на «Отмена» — случайный Enter ничего не сделает. on_ok — по «Да».
## Закрыли окно любым способом — оно удаляется само
func confirm(title: String, text: String, ok_text: String, on_ok: Callable) -> ConfirmationDialog:
	var dialog: ConfirmationDialog = ConfirmationDialog.new()
	dialog.title = title
	dialog.dialog_text = text
	dialog.ok_button_text = ok_text
	dialog.cancel_button_text = "Отмена"
	dialog.get_ok_button().custom_minimum_size = Vector2(120, 40)
	dialog.get_cancel_button().custom_minimum_size = Vector2(120, 40)
	dialog.confirmed.connect(on_ok)
	dialog.visibility_changed.connect(_on_dialog_visibility_changed.bind(dialog))
	add_child(dialog)
	dialog.popup_centered()
	dialog.get_cancel_button().grab_focus()
	return dialog


## Запомнить, чем пользуется игрок. true — режим поменялся (пора перекрасить рамки)
static func note_input(event: InputEvent) -> bool:
	var keyboard: bool = keyboard_used
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed:
			keyboard = false
	else:
		for action: StringName in KEYBOARD_ACTIONS:
			if event.is_action_pressed(action):
				keyboard = true
	if keyboard == keyboard_used:
		return false
	keyboard_used = keyboard
	return true


## Рамка фокуса на экране root: с клавиатуры — обычная тема, иначе — без рамок.
## Тема с корня достаётся всем кнопкам и окнам экрана
static func apply_focus_frame(root: Control) -> void:
	if keyboard_used:
		root.theme = MENU_THEME
		return
	if theme_without_focus == null:
		theme_without_focus = MENU_THEME.duplicate()
		var empty: StyleBoxEmpty = StyleBoxEmpty.new()
		for type: String in ["Button", "CheckButton", "HSlider", "ScrollContainer"]:
			theme_without_focus.set_stylebox(&"focus", type, empty)
		theme_without_focus.set_stylebox(&"tab_focus", &"TabContainer", empty)
	root.theme = theme_without_focus


func _on_dialog_visibility_changed(dialog: ConfirmationDialog) -> void:
	if not dialog.visible:
		dialog.queue_free()
