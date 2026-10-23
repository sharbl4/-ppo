extends Control

# Экран победы: итоговый счёт и кнопка «Заново»

## С какого уровня начинать новую игру
@export_file("*.tscn") var first_level: String = "res://levels/test_level.tscn"

@onready var score_label: Label = $Center/VBox/ScoreLabel
@onready var restart_button: Button = $Center/VBox/RestartButton


func _ready() -> void:
	score_label.text = "Счёт: %d" % GameState.score
	restart_button.pressed.connect(_on_restart_pressed)


func _on_restart_pressed() -> void:
	GameState.reset_game()
	get_tree().change_scene_to_file(first_level)
