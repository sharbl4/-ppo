extends MenuScreen

## Главное меню: «Играть» (выбор уровня), «Магазин», «Мои уровни», «Настройки»,
## «Авторы», «Выход» (на телефоне кнопки нет). Внизу — жетоны в кошельке.
## Escape спрашивает «Выйти из игры?» (фокус на «Отмена»),
## кнопка «назад» на телефоне закрывает игру сразу, как принято на телефоне.
## В отладочной сборке клавиша G открывает витрину компонентов (ui/debug).

const LEVEL_SELECT: String = "res://ui/menus/level_select.tscn"
const SHOP: String = "res://ui/menus/shop.tscn"
const MY_LEVELS: String = "res://ui/menus/my_levels.tscn"
const SETTINGS: String = "res://ui/screens/settings_screen.tscn"
const CREDITS: String = "res://ui/menus/credits.tscn"
const GALLERY: String = "res://ui/debug/component_gallery.tscn"
const GALLERY_ACTION: StringName = &"debug_component_gallery"
const GALLERY_KEY: Key = KEY_G

# Открытое окно «Выйти из игры?» (или null)
var _quit_dialog: Dialog = null

@onready var _play_button: Button = $Center/VBox/Buttons/PlayButton
@onready var _shop_button: Button = $Center/VBox/Buttons/ShopButton
@onready var _my_levels_button: Button = $Center/VBox/Buttons/MyLevelsButton
@onready var settings_button: Button = $Center/VBox/Buttons/SettingsButton
@onready var _credits_button: Button = $Center/VBox/Buttons/CreditsButton
@onready var _exit_button: Button = $Center/VBox/Buttons/ExitButton
@onready var wallet_label: Label = $Center/VBox/WalletLabel


func _ready() -> void:
	_play_button.pressed.connect(GameState.go_to_scene.bind(LEVEL_SELECT))
	_shop_button.pressed.connect(GameState.go_to_scene.bind(SHOP))
	_my_levels_button.pressed.connect(GameState.go_to_scene.bind(MY_LEVELS))
	settings_button.pressed.connect(GameState.go_to_scene.bind(SETTINGS))
	_credits_button.pressed.connect(GameState.go_to_scene.bind(CREDITS))
	_exit_button.pressed.connect(go_back)
	wallet_label.text = "Жетонов метро: %d" % Progress.wallet_tokens
	# На телефоне игру закрывают жестом системы, кнопка не нужна
	_exit_button.visible = not OS.has_feature("mobile")
	_play_button.grab_focus()
	if OS.is_debug_build() and not InputMap.has_action(GALLERY_ACTION):
		# Действие создаём здесь, а не в project.godot, чтобы его не было в релизе
		InputMap.add_action(GALLERY_ACTION)
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = GALLERY_KEY
		InputMap.action_add_event(GALLERY_ACTION, key)


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed(GALLERY_ACTION):
		get_viewport().set_input_as_handled()
		GameState.go_to_scene(GALLERY)
		return
	super(event)


## «Назад» телефона и кнопка «Выход» — выход из игры
func go_back() -> void:
	get_tree().quit()


## Escape — сначала спросить
func cancel_pressed() -> void:
	if is_instance_valid(_quit_dialog) and _quit_dialog.is_open:
		return
	_quit_dialog = confirm("Выйти из игры?", "Прогресс сохранён.", "Выйти", get_tree().quit)
	_quit_dialog.name = "QuitDialog"
