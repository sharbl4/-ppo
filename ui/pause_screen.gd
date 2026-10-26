extends CanvasLayer

# Экран паузы поверх уровня: «Продолжить», «Заново», «В меню» и ползунки
# громкости музыки и звуков (сохраняются в save.json, когда ползунок отпустили
# или пауза закрылась).
# Работает всегда (process_mode = Always): ловит Escape и уход приложения в фон
# и на паузе, и без неё. Сама пауза — в GameState (pause_game / resume_game).
# Открывается кнопкой в HUD, Escape, кнопкой «назад» на телефоне и сама,
# когда приложение уходит в фон или окно теряет фокус. Назад игра сама не
# продолжается — ждём «Продолжить». На экранах проигрыша и победы не открывается.

## Главное меню
@export_file("*.tscn") var main_menu: String = "res://ui/main_menu.tscn"

# Как «назад» работал до уровня — вернём при выходе
var quit_on_go_back_before: bool = true
# Громкость меняли, а на диск ещё не записали
var volume_changed: bool = false

@onready var continue_button: Button = $Root/Center/VBox/Columns/Buttons/ContinueButton
@onready var restart_button: Button = $Root/Center/VBox/Columns/Buttons/RestartButton
@onready var menu_button: Button = $Root/Center/VBox/Columns/Buttons/MenuButton
@onready var music_label: Label = $Root/Center/VBox/Columns/Volume/MusicLabel
@onready var music_slider: HSlider = $Root/Center/VBox/Columns/Volume/MusicSlider
@onready var sfx_label: Label = $Root/Center/VBox/Columns/Volume/SfxLabel
@onready var sfx_slider: HSlider = $Root/Center/VBox/Columns/Volume/SfxSlider


func _ready() -> void:
	visible = false
	GameState.game_paused.connect(_on_game_paused)
	GameState.game_resumed.connect(_on_game_resumed)
	continue_button.pressed.connect(GameState.resume_game)
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	music_slider.drag_ended.connect(_on_slider_released)
	sfx_slider.drag_ended.connect(_on_slider_released)
	# На телефоне «назад» по умолчанию закрывает игру. На уровне — это пауза
	quit_on_go_back_before = get_tree().is_quit_on_go_back()
	get_tree().set_quit_on_go_back(false)


## Ушли с уровня — «назад» снова работает как обычно (в меню закрывает игру)
func _exit_tree() -> void:
	get_tree().set_quit_on_go_back(quit_on_go_back_before)


## Escape: открыть паузу или закрыть, если открыта
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		toggle()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	match what:
		# Приложение ушло в фон или окно потеряло фокус — автопауза
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, \
				NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			GameState.pause_game()
		# Кнопка «назад» на телефоне — как Escape
		NOTIFICATION_WM_GO_BACK_REQUEST:
			toggle()


## Пауза открыта — продолжить, иначе — поставить на паузу (если сейчас можно)
func toggle() -> void:
	if GameState.paused_by_player:
		GameState.resume_game()
	else:
		GameState.pause_game()


func _on_game_paused() -> void:
	# Ползунки — по текущей громкости (без сигнала, чтобы не щёлкать)
	music_slider.set_value_no_signal(GameState.music_volume * 100.0)
	sfx_slider.set_value_no_signal(GameState.sfx_volume * 100.0)
	update_labels()
	visible = true


func _on_game_resumed() -> void:
	save_volume()
	visible = false


func _on_restart_pressed() -> void:
	save_volume()
	GameState.restart_level()


func _on_menu_pressed() -> void:
	save_volume()
	GameState.go_to_scene(main_menu)


func _on_music_changed(value: float) -> void:
	GameState.set_music_volume(value / 100.0)
	volume_changed = true
	update_labels()


## Громкость звуков: сразу пробный щелчок, чтобы было слышно, как громко
func _on_sfx_changed(value: float) -> void:
	GameState.set_sfx_volume(value / 100.0)
	volume_changed = true
	update_labels()
	Sfx.play(&"click")


## Отпустили ползунок — записываем
func _on_slider_released(_value_changed: bool) -> void:
	save_volume()


func update_labels() -> void:
	music_label.text = "Музыка: %d%%" % roundi(GameState.music_volume * 100.0)
	sfx_label.text = "Звуки: %d%%" % roundi(GameState.sfx_volume * 100.0)


## Записать громкость в save.json, если её меняли
func save_volume() -> void:
	if volume_changed:
		volume_changed = false
		GameState.save_game()
