extends CanvasLayer

# Экран проигрыша: появляется поверх уровня, когда кончились жизни.
# Работает на паузе (process_mode = When Paused), остальная игра стоит.

## Главное меню
@export_file("*.tscn") var main_menu: String = "res://ui/main_menu.tscn"

@onready var score_label: Label = $Root/Center/VBox/Stats/ScoreLabel
@onready var restart_button: Button = $Root/Center/VBox/Buttons/RestartButton
@onready var menu_button: Button = $Root/Center/VBox/Buttons/MenuButton


func _ready() -> void:
	visible = false
	GameState.game_over.connect(_on_game_over)
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)


func _on_game_over() -> void:
	# Счёт ещё не откачен: показываем, сколько набрано за попытку
	score_label.text = "Счёт: %d" % GameState.score
	visible = true


func _on_restart_pressed() -> void:
	GameState.restart_level()


func _on_menu_pressed() -> void:
	GameState.go_to_scene(main_menu)
