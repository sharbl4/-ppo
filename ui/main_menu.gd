extends MenuScreen

# Главное меню: «Играть» (выбор уровня), «Магазин», «Мои уровни», «Настройки»,
# «Авторы», «Выход» (на телефоне кнопки нет). Внизу — жетоны в кошельке.
# «Назад» (Escape, кнопка телефона) здесь закрывает игру.

const LEVEL_SELECT: String = "res://ui/level_select.tscn"
const SHOP: String = "res://ui/shop.tscn"
const MY_LEVELS: String = "res://ui/my_levels.tscn"
const SETTINGS: String = "res://ui/settings_screen.tscn"
const CREDITS: String = "res://ui/credits.tscn"

@onready var play_button: Button = $Center/VBox/Buttons/PlayButton
@onready var shop_button: Button = $Center/VBox/Buttons/ShopButton
@onready var my_levels_button: Button = $Center/VBox/Buttons/MyLevelsButton
@onready var settings_button: Button = $Center/VBox/Buttons/SettingsButton
@onready var credits_button: Button = $Center/VBox/Buttons/CreditsButton
@onready var exit_button: Button = $Center/VBox/Buttons/ExitButton
@onready var wallet_label: Label = $Center/VBox/WalletLabel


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


## «Назад» в главном меню — выход из игры
func go_back() -> void:
	get_tree().quit()
