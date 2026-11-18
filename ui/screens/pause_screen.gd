extends CanvasLayer

## Пауза поверх уровня — шторка сверху (Sheet) над размытым кадром игры:
## «Продолжить», ниже в ряд «Заново», «Настройки», «В меню». Закрыть шторку (смахнуть
## вверх, крестик, касание по затемнению, Escape, «назад» телефона) — тоже «Продолжить».
## Размытие дешёвое: при открытии один снимок кадра, уменьшенный в PAUSE_BLUR_DOWNSCALE
## раз и растянутый обратно (без шейдера на каждый кадр).
## Настройки — шторка поверх паузы (SettingsSheet); пока она открыта, Escape и «назад»
## закрывают её, а не паузу.
## Работает всегда (process_mode = Always): ловит Escape и уход приложения в фон
## и на паузе, и без неё. Сама пауза — в GameState (pause_game / resume_game).
## Открывается кнопкой в HUD, Escape, кнопкой «назад» на телефоне и сама,
## когда приложение уходит в фон или окно теряет фокус. Назад игра сама не
## продолжается — ждём «Продолжить». На экранах проигрыша и победы не открывается.

## Главное меню
@export_file("*.tscn") var main_menu: String = "res://ui/menus/main_menu.tscn"

# Как «назад» работал до уровня — вернём при выходе
var quit_on_go_back_before: bool = true
# Открытая поверх паузы шторка настроек (или null)
var settings: SettingsSheet = null

# Шторка паузы, пока пауза открыта (или null)
var _sheet: Sheet = null
var _buttons: Dictionary[String, GameButton] = {}
var _blur_tween: Tween

@onready var _root: Control = $Root
@onready var _blur: TextureRect = $Root/Blur


func _ready() -> void:
	GameState.game_paused.connect(_on_game_paused)
	GameState.game_resumed.connect(_on_game_resumed)
	# На телефоне «назад» по умолчанию закрывает игру. На уровне — это пауза
	quit_on_go_back_before = get_tree().is_quit_on_go_back()
	get_tree().set_quit_on_go_back(false)


## Рамка фокуса — только после клавиатуры (общая логика в MenuScreen). Режим могла
## поменять и шторка (она получает ввод раньше) — красим всегда, это ничего не стоит
func _input(event: InputEvent) -> void:
	MenuScreen.note_input(event)
	MenuScreen.apply_focus_frame(_root)


## Escape: открыть паузу (открытую закрывает сама шторка, открытые настройки — тоже сами)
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
		# Кнопка «назад» на телефоне — как Escape. Открыты настройки — закрывает их
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if settings != null:
				settings.close()
			else:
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


## Шторка паузы открыта (во время ухода — уже нет)
func is_shown() -> bool:
	return _sheet != null


## Кнопка шторки паузы по имени (ContinueButton, RestartButton, SettingsButton,
## MenuButton). Пауза закрыта — null
func get_button(button_name: String) -> GameButton:
	return _buttons.get(button_name) if is_shown() else null


func _on_game_paused() -> void:
	MenuScreen.apply_focus_frame(_root)
	_show_blur()
	_sheet = _make_sheet()
	_sheet.closed.connect(_on_sheet_closed)
	_sheet.open(_root)
	_buttons["ContinueButton"].grab_focus()


func _on_game_resumed() -> void:
	if _sheet != null:
		var sheet: Sheet = _sheet
		_sheet = null
		sheet.close(false)
	_hide_blur()


## Шторку закрыли сами (смахнули, крестик, Escape) — продолжаем
func _on_sheet_closed() -> void:
	_sheet = null
	GameState.resume_game()


func _make_sheet() -> Sheet:
	var sheet: Sheet = Sheet.new()
	sheet.name = "PauseSheet"
	sheet.title = "Пауза"
	_buttons.clear()
	var resume: GameButton = _add_button(sheet.body, "ContinueButton", "Продолжить", &"play",
			GameButton.Variant.PRIMARY)
	resume.size_preset = GameButton.Size.LARGE
	resume.pressed.connect(GameState.resume_game)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	sheet.body.add_child(row)
	var restart_text: String = "С начала" if GameState.current_level_path in [Levels.CHAPTER_ONE, Levels.CHAPTER_TWO, Levels.CHAPTER_THREE] else "Заново"
	_add_button(row, "RestartButton", restart_text, &"rotate-ccw",
			GameButton.Variant.SECONDARY).pressed.connect(GameState.restart_level)
	_add_button(row, "SettingsButton", "Настройки", &"settings",
			GameButton.Variant.SECONDARY).pressed.connect(_open_settings)
	var menu: GameButton = _add_button(row, "MenuButton", "В меню", &"house", GameButton.Variant.GHOST)
	menu.sound = UiTokens.SOUND_BACK
	menu.pressed.connect(_on_menu_pressed)
	return sheet


func _add_button(parent: Control, button_name: String, text: String, icon: StringName,
		variant: GameButton.Variant) -> GameButton:
	var button: GameButton = GameButton.new()
	button.name = button_name
	button.text = text
	button.icon_name = icon
	button.variant = variant
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	_buttons[button_name] = button
	return button


## Размытый кадр игры под шторкой: снимок, уменьшенный и растянутый обратно.
## Без снимка (нет экрана — тесты без окна) — только затемнение шторки
func _show_blur() -> void:
	var image: Image = null
	if DisplayServer.get_name() != "headless":
		image = get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return
	var scale_down: int = UiTokens.PAUSE_BLUR_DOWNSCALE
	image.resize(maxi(int(image.get_width() / float(scale_down)), 1),
			maxi(int(image.get_height() / float(scale_down)), 1),
			Image.INTERPOLATE_BILINEAR)
	_blur.texture = ImageTexture.create_from_image(image)
	_blur.visible = true
	_blur.modulate.a = 0.0
	_blur_tween = UiMotion.restart(self, _blur_tween)
	UiMotion.ease_property(_blur_tween, _blur, ^"modulate:a", 1.0,
			UiMotion.fade_time(UiTokens.DURATION_NORMAL), UiTokens.EASE_APPEAR)


func _hide_blur() -> void:
	if not _blur.visible:
		return
	_blur_tween = UiMotion.restart(self, _blur_tween)
	UiMotion.ease_property(_blur_tween, _blur, ^"modulate:a", 0.0,
			UiMotion.fade_time(UiTokens.DURATION_SMOOTH), UiTokens.EASE_LEAVE)
	_blur_tween.tween_callback(_blur.hide)


func _on_menu_pressed() -> void:
	if LevelEditorRuntime.is_playtest:
		LevelEditorRuntime.cancel_playtest()
	else:
		GameState.go_to_scene(main_menu)


## Настройки поверх паузы. Закрыли — снова пауза
func _open_settings() -> void:
	settings = SettingsSheet.show_over(_root)
	settings.closed.connect(_on_settings_closed)


func _on_settings_closed() -> void:
	settings = null
	if is_shown():
		_buttons["SettingsButton"].grab_focus()
