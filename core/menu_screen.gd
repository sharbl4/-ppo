class_name MenuScreen
extends Control

## Общее для экранов меню (выбор уровня, настройки, авторы…):
## - Escape — cancel_pressed(), кнопка «назад» на телефоне — go_back().
##   Обычно это одно и то же — «Назад»: в главное меню. Экран может открыться поверх
##   другого — тогда overlay = true и «Назад» его закрывает (closed).
##   Пока экран открыт, «назад» на телефоне не закрывает игру: решает go_back().
## - Рамка фокуса видна, только если последний ввод был с клавиатуры (стрелки, Tab,
##   Enter) или пульта. Касание и мышь её прячут. Режим общий для всех экранов.
##   Экраны, которые не MenuScreen (пауза, проигрыш), зовут note_input() и
##   apply_focus_frame() сами.
## - confirm() — диалог «Да / Отмена» (Dialog), фокус на «Отмена».
## - Открыто окно поверх экрана (диалог, шторка) — Escape и «назад» телефона
##   закрывают сначала его (Overlay), экран остаётся.

## Экран закрылся (только если открыт поверх другого)
signal closed

const MENU_THEME: Theme = preload("res://ui/theme/menu_theme.tres")
## Действия клавиатуры и пульта, после которых показываем рамку фокуса
const KEYBOARD_ACTIONS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right",
		&"ui_focus_next", &"ui_focus_prev", &"ui_accept"]

## Последний ввод был с клавиатуры или пульта — рамка фокуса видна
static var keyboard_used: bool = false
# Темы без рамок фокуса: исходная тема -> её копия без рамок (собирается при первой надобности)
static var _without_focus: Dictionary = {}

## Открыт поверх другого экрана: «Назад» закрывает его, а не ведёт в меню
var overlay: bool = false
# Как «назад» работал до этого экрана — вернём, когда уйдём
var quit_on_go_back_before: bool = true


func _enter_tree() -> void:
	quit_on_go_back_before = get_tree().is_quit_on_go_back()
	get_tree().set_quit_on_go_back(false)
	apply_focus_frame(self)


func _input(event: InputEvent) -> void:
	# Режим мог поменять и окно поверх экрана (оно получает ввод раньше) — красим всегда,
	# тема та же — это ничего не стоит
	note_input(event)
	apply_focus_frame(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel_pressed()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not Overlay.close_top(get_tree()):
		go_back()


func _exit_tree() -> void:
	get_tree().set_quit_on_go_back(quit_on_go_back_before)


## Escape. Обычно — как «Назад»; главное меню вместо этого спрашивает, выйти ли
func cancel_pressed() -> void:
	go_back()


## «Назад» (кнопка на экране и «назад» телефона): на экран под этим в стеке UiRouter
## (обычно главное меню). Главное меню закрывает игру
func go_back() -> void:
	if overlay:
		closed.emit()
		queue_free()
	else:
		GameState.go_to_scene(UiRouter.previous(), true)


## Окно подтверждения: заголовок, текст, кнопка «Да» с надписью ok_text и «Отмена».
## Фокус на «Отмена» — случайный Enter ничего не сделает. on_ok — по «Да».
## danger — «Да» красная (сброс, удаление). Закрыли окно любым способом — оно удаляется само
func confirm(title: String, text: String, ok_text: String, on_ok: Callable, danger: bool = false) -> Dialog:
	return Dialog.ask(self, title, text, ok_text, on_ok, danger)


func add_jvcr_links(parent: Container) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.name = "JvcrLinks"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"h_separation", UiTokens.SPACE_2)
	parent.add_child(row)
	const LINKS := {
		"JVCR · ВКонтакте": "https://vk.ru/jvcr1",
		"JVCR · Instagram": "https://www.instagram.com/jvcromsk/",
	}
	for caption: String in LINKS:
		var link := GameButton.new()
		link.text = caption
		link.size_preset = GameButton.Size.SMALL
		link.variant = GameButton.Variant.SECONDARY
		link.pressed.connect(_open_social_link.bind(LINKS[caption]))
		row.add_child(link)
	return row


func _open_social_link(url: String) -> void:
	if OS.shell_open(url) != OK:
		Toast.show_message(self, "Не удалось открыть ссылку")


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


## Рамка фокуса на экране root: с клавиатуры — своя тема экрана, иначе — она же без рамок.
## Тема с корня достаётся всем кнопкам и окнам экрана. Своя тема — та, что стояла
## на корне при первом вызове (нет — старая MENU_THEME); запоминается в метаданных корня
static func apply_focus_frame(root: Control) -> void:
	if not root.has_meta(&"base_theme"):
		root.set_meta(&"base_theme", root.theme if root.theme != null else MENU_THEME)
	var base: Theme = root.get_meta(&"base_theme")
	root.theme = base if keyboard_used else _theme_without_focus(base)


## Копия темы без рамок фокуса: у всех типов и вариаций focus и tab_focus — пустые
static func _theme_without_focus(base: Theme) -> Theme:
	if _without_focus.has(base):
		return _without_focus[base]
	var copy: Theme = base.duplicate()
	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	for type: StringName in copy.get_type_list():
		for item: StringName in [&"focus", &"tab_focus"]:
			if copy.has_stylebox(item, type):
				copy.set_stylebox(item, type, empty)
	# Встроенные типы без своей рамки в теме берут её из темы по умолчанию — гасим явно
	for type: StringName in [&"Button", &"CheckButton", &"HSlider", &"ScrollContainer"]:
		copy.set_stylebox(&"focus", type, empty)
	copy.set_stylebox(&"tab_focus", &"TabContainer", empty)
	_without_focus[base] = copy
	return copy
