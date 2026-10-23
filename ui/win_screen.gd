extends Control

# Экран победы: итоговый счёт и кнопки «Заново» и «В меню»

## С какого уровня начинать новую игру
@export_file("*.tscn") var first_level: String = "res://levels/test_level.tscn"
## Главное меню
@export_file("*.tscn") var main_menu: String = "res://ui/main_menu.tscn"

@onready var score_label: Label = $Center/VBox/Stats/ScoreLabel
@onready var restart_button: Button = $Center/VBox/Buttons/RestartButton
@onready var menu_button: Button = $Center/VBox/Buttons/MenuButton


func _ready() -> void:
	score_label.text = "Счёт: %d" % GameState.score
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)


func _on_restart_pressed() -> void:
	GameState.reset_game()
	GameState.go_to_scene(first_level)


func _on_menu_pressed() -> void:
	GameState.go_to_scene(main_menu)
