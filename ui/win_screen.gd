extends Control

# Экран победы: счёт, жетоны и кнопки «Заново» и «В меню»

## С какого уровня начинать новую игру
@export_file("*.tscn") var first_level: String = "res://levels/test_level.tscn"
## Главное меню
@export_file("*.tscn") var main_menu: String = "res://ui/main_menu.tscn"

@onready var score_label: Label = $Center/VBox/Stats/ScoreLabel
@onready var life_bonus_label: Label = $Center/VBox/Stats/LifeBonusLabel
@onready var level_tokens_label: Label = $Center/VBox/Stats/LevelTokensLabel
@onready var wallet_label: Label = $Center/VBox/Stats/WalletLabel
@onready var restart_button: Button = $Center/VBox/Buttons/RestartButton
@onready var menu_button: Button = $Center/VBox/Buttons/MenuButton


func _ready() -> void:
	score_label.text = "Счёт: %d" % GameState.score
	life_bonus_label.text = "Бонус за жизни: +%d" % GameState.last_life_bonus
	level_tokens_label.text = "Жетоны за уровень: %d" % GameState.last_level_tokens
	wallet_label.text = "Всего жетонов: %d" % GameState.wallet_tokens
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)


func _on_restart_pressed() -> void:
	GameState.reset_game()
	GameState.go_to_scene(first_level)


func _on_menu_pressed() -> void:
	GameState.go_to_scene(main_menu)
