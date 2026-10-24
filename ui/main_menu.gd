extends Control

# Главное меню: «Играть» и «Выход»

## С какого уровня начинать игру
@export_file("*.tscn") var first_level: String = "res://levels/level_sandbox.tscn"

@onready var play_button: Button = $Center/VBox/Buttons/PlayButton
@onready var exit_button: Button = $Center/VBox/Buttons/ExitButton
@onready var wallet_label: Label = $Center/VBox/WalletLabel


func _ready() -> void:
	play_button.pressed.connect(_on_play_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	wallet_label.text = "Всего жетонов: %d" % GameState.wallet_tokens
	# На телефоне игру закрывают жестом системы, кнопка не нужна
	exit_button.visible = not OS.has_feature("mobile")


func _on_play_pressed() -> void:
	GameState.reset_game()
	GameState.go_to_scene(first_level)


func _on_exit_pressed() -> void:
	get_tree().quit()
