extends MenuScreen

# Экран победы: счёт, время, рекорды уровня, жетоны и кнопки «Заново» и «В меню»

## С какого уровня начинать новую игру
@export_file("*.tscn") var first_level: String = "res://levels/test_level.tscn"
## Главное меню
@export_file("*.tscn") var main_menu: String = "res://ui/main_menu.tscn"

## Цвет строки с новым рекордом
const RECORD_COLOR: Color = Color(1.0, 0.85, 0.3)

@onready var score_label: Label = $Center/VBox/Stats/ScoreLabel
@onready var time_label: Label = $Center/VBox/Stats/TimeLabel
@onready var level_score_label: Label = $Center/VBox/Stats/LevelScoreLabel
@onready var debug_label: Label = $Center/VBox/Stats/DebugLabel
@onready var life_bonus_label: Label = $Center/VBox/Stats/LifeBonusLabel
@onready var level_tokens_label: Label = $Center/VBox/Stats/LevelTokensLabel
@onready var wallet_label: Label = $Center/VBox/Stats/WalletLabel
@onready var restart_button: Button = $Center/VBox/Buttons/RestartButton
@onready var menu_button: Button = $Center/VBox/Buttons/MenuButton


func _ready() -> void:
	score_label.text = "Счёт: %d" % GameState.score
	show_records()
	life_bonus_label.text = "Бонус за жизни: +%d" % GameState.last_life_bonus
	level_tokens_label.text = "Жетоны за уровень: %d" % GameState.last_level_tokens
	wallet_label.text = "Всего жетонов: %d" % GameState.wallet_tokens
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)


## Время и очки за уровень: «новый рекорд!» или лучший результат рядом
func show_records() -> void:
	var record: Dictionary = GameState.get_record(GameState.last_level_path)
	time_label.text = "Время: " + GameState.format_time(GameState.last_level_time)
	if GameState.last_new_time_record:
		time_label.text += " — новый рекорд!"
		time_label.modulate = RECORD_COLOR
	elif record.has("time"):
		time_label.text += " (лучшее %s)" % GameState.format_time(record["time"])

	level_score_label.text = "Очки за уровень: %d" % GameState.last_level_score
	if GameState.last_new_score_record:
		level_score_label.text += " — новый рекорд!"
		level_score_label.modulate = RECORD_COLOR
	elif record.has("score"):
		level_score_label.text += " (лучший %d)" % record["score"]

	debug_label.visible = GameState.last_debug_tuned


func _on_restart_pressed() -> void:
	GameState.reset_game()
	GameState.go_to_scene(first_level)


func _on_menu_pressed() -> void:
	GameState.go_to_scene(main_menu)
