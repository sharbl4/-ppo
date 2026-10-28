extends CanvasLayer

## Экран проигрыша: появляется поверх уровня, когда кончились жизни.
## Работает на паузе (process_mode = When Paused), остальная игра стоит.

## Главное меню
@export_file("*.tscn") var main_menu: String = "res://ui/menus/main_menu.tscn"

@onready var score_label: Label = $Root/Center/VBox/Stats/ScoreLabel
@onready var _lost_tokens_label: Label = $Root/Center/VBox/Stats/LostTokensLabel
@onready var restart_button: Button = $Root/Center/VBox/Buttons/RestartButton
@onready var menu_button: Button = $Root/Center/VBox/Buttons/MenuButton


func _ready() -> void:
	visible = false
	GameState.game_over.connect(_on_game_over)
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)


## Рамка фокуса — только после клавиатуры (общая логика в MenuScreen)
func _input(event: InputEvent) -> void:
	if visible and MenuScreen.note_input(event):
		MenuScreen.apply_focus_frame($Root)


func _on_game_over() -> void:
	MenuScreen.apply_focus_frame($Root)
	# Счёт ещё не откачен: показываем, сколько набрано за попытку
	score_label.text = "Счёт: %d" % GameState.score
	# Жетоны за попытку сгорят при перезапуске. Нет жетонов — строку прячем
	_lost_tokens_label.text = "Потеряно жетонов: %d" % GameState.level_tokens
	_lost_tokens_label.visible = GameState.level_tokens > 0
	visible = true


func _on_restart_pressed() -> void:
	GameState.restart_level()


func _on_menu_pressed() -> void:
	GameState.go_to_scene(main_menu)
