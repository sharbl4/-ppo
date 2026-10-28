extends MenuScreen

# Главное меню: «Играть» (выбор уровня), «Магазин», «Мои уровни», «Настройки»,
# «Авторы», «Выход» (на телефоне кнопки нет). Внизу — жетоны в кошельке.
# Escape спрашивает «Выйти из игры?» (фокус на «Отмена»),
# кнопка «назад» на телефоне закрывает игру сразу, как принято на телефоне.

const LEVEL_SELECT: String = "res://ui/menus/level_select.tscn"
const SHOP: String = "res://ui/menus/shop.tscn"
const MY_LEVELS: String = "res://ui/menus/my_levels.tscn"
const SETTINGS: String = "res://ui/screens/settings_screen.tscn"
const CREDITS: String = "res://ui/menus/credits.tscn"

@onready var play_button: Button = $Center/VBox/Buttons/PlayButton
@onready var shop_button: Button = $Center/VBox/Buttons/ShopButton
@onready var my_levels_button: Button = $Center/VBox/Buttons/MyLevelsButton
@onready var settings_button: Button = $Center/VBox/Buttons/SettingsButton
@onready var credits_button: Button = $Center/VBox/Buttons/CreditsButton
@onready var exit_button: Button = $Center/VBox/Buttons/ExitButton
@onready var wallet_label: Label = $Center/VBox/WalletLabel

# Открытое окно «Выйти из игры?» (или null)
var quit_dialog: ConfirmationDialog = null


func _ready() -> void:
	play_button.pressed.connect(GameState.go_to_scene.bind(LEVEL_SELECT))
	shop_button.pressed.connect(GameState.go_to_scene.bind(SHOP))
	my_levels_button.pressed.connect(GameState.go_to_scene.bind(MY_LEVELS))
	settings_button.pressed.connect(GameState.go_to_scene.bind(SETTINGS))
	credits_button.pressed.connect(GameState.go_to_scene.bind(CREDITS))
	exit_button.pressed.connect(go_back)
	wallet_label.text = "Жетонов метро: %d" % GameState.wallet_tokens
	# На телефоне игру закрывают жестом системы, кнопка не нужна
	exit_button.visible = not OS.has_feature("mobile")
	play_button.grab_focus()


## «Назад» телефона и кнопка «Выход» — выход из игры
func go_back() -> void:
	get_tree().quit()


## Escape — сначала спросить
func cancel_pressed() -> void:
	if is_instance_valid(quit_dialog):
		return
	quit_dialog = confirm("Выйти из игры?", "Прогресс сохранён.", "Выйти", get_tree().quit)
	quit_dialog.name = "QuitDialog"
