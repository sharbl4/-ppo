extends CanvasLayer

## Экран паузы поверх уровня: «Продолжить», «Заново», «Настройки», «В меню».
## Настройки открываются поверх паузы (тот же экран, что из главного меню);
## пока они открыты, Escape и «назад» закрывают их, а не паузу.
## Работает всегда (process_mode = Always): ловит Escape и уход приложения в фон
## и на паузе, и без неё. Сама пауза — в GameState (pause_game / resume_game).
## Открывается кнопкой в HUD, Escape, кнопкой «назад» на телефоне и сама,
## когда приложение уходит в фон или окно теряет фокус. Назад игра сама не
## продолжается — ждём «Продолжить». На экранах проигрыша и победы не открывается.

const SETTINGS_SCENE: PackedScene = preload("res://ui/screens/settings_screen.tscn")

## Главное меню
@export_file("*.tscn") var main_menu: String = "res://ui/menus/main_menu.tscn"

# Как «назад» работал до уровня — вернём при выходе
var quit_on_go_back_before: bool = true
# Открытые поверх паузы настройки (или null)
var settings: Control = null

@onready var _continue_button: Button = $Root/Center/VBox/Buttons/ContinueButton
@onready var restart_button: Button = $Root/Center/VBox/Buttons/RestartButton
@onready var settings_button: Button = $Root/Center/VBox/Buttons/SettingsButton
@onready var menu_button: Button = $Root/Center/VBox/Buttons/MenuButton


func _ready() -> void:
	visible = false
	GameState.game_paused.connect(_on_game_paused)
	GameState.game_resumed.connect(_on_game_resumed)
	_continue_button.pressed.connect(GameState.resume_game)
	restart_button.pressed.connect(_on_restart_pressed)
	settings_button.pressed.connect(_open_settings)
	menu_button.pressed.connect(_on_menu_pressed)
	# На телефоне «назад» по умолчанию закрывает игру. На уровне — это пауза
	quit_on_go_back_before = get_tree().is_quit_on_go_back()
	get_tree().set_quit_on_go_back(false)


## Escape: открыть паузу или закрыть, если открыта (открытые настройки закрываются сами)
## Рамка фокуса — только после клавиатуры (общая логика в MenuScreen)
func _input(event: InputEvent) -> void:
	if MenuScreen.note_input(event):
		MenuScreen.apply_focus_frame($Root)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and settings == null:
		toggle()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	match what:
		# Приложение ушло в фон или окно потеряло фокус — автопауза
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, \
				NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			GameState.pause_game()
		# Кнопка «назад» на телефоне — как Escape. Открыты настройки — их закроют они сами
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if settings == null:
				toggle()


## Ушли с уровня — «назад» снова работает как обычно (в меню закрывает игру)
func _exit_tree() -> void:
	get_tree().set_quit_on_go_back(quit_on_go_back_before)


## Пауза открыта — продолжить, иначе — поставить на паузу (если сейчас можно)
func toggle() -> void:
	if GameState.paused_by_player:
		GameState.resume_game()
	else:
		GameState.pause_game()


func _on_game_paused() -> void:
	MenuScreen.apply_focus_frame($Root)
	visible = true
	_continue_button.grab_focus()


func _on_game_resumed() -> void:
	visible = false


func _on_restart_pressed() -> void:
	GameState.restart_level()


func _on_menu_pressed() -> void:
	GameState.go_to_scene(main_menu)


## Настройки поверх паузы. «Назад» в них — снова пауза
func _open_settings() -> void:
	settings = SETTINGS_SCENE.instantiate()
	settings.set("overlay", true)
	settings.closed.connect(_on_settings_closed)
	$Root.add_child(settings)


func _on_settings_closed() -> void:
	settings = null
	settings_button.grab_focus()
