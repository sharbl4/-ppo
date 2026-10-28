extends MenuScreen

## Экран победы (финал): вся игра пройдена. Общий счёт, общее время прохождения
## всех уровней и жетоны в кошельке. Итоги последнего уровня — на экране итогов
## (level_complete) перед этим экраном. Позже перед ним встанет финальная сцена.
## «Играть заново» — с первого основного уровня, «В меню»; Escape и «назад» — в меню.

@onready var score_label: Label = $Center/VBox/Stats/ScoreLabel
@onready var time_label: Label = $Center/VBox/Stats/TimeLabel
@onready var wallet_label: Label = $Center/VBox/Stats/WalletLabel
@onready var restart_button: Button = $Center/VBox/Buttons/RestartButton
@onready var menu_button: Button = $Center/VBox/Buttons/MenuButton


func _ready() -> void:
	score_label.text = "Общий счёт: %d" % GameState.score
	time_label.text = "Общее время: " + GameState.format_time(GameState.run_time)
	wallet_label.text = "Жетонов метро: %d" % Progress.wallet_tokens
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(go_back)
	restart_button.grab_focus()


func _on_restart_pressed() -> void:
	GameState.reset_game()
	GameState.go_to_scene(Levels.first_main())
