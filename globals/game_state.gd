extends Node

signal lives_changed(lives: int)
signal score_changed(score: int)

## Сколько жизней даётся на уровень
const MAX_LIVES: int = 3

var lives: int = MAX_LIVES
var score: int = 0
# Счёт на начало уровня: к нему откатываемся, если жизни кончились
var level_start_score: int = 0


## Начать уровень: запомнить счёт и восстановить жизни
func start_level() -> void:
	level_start_score = score
	reset_lives()


## Новая игра с нуля: счёт и жизни как в начале
func reset_game() -> void:
	score = 0
	level_start_score = 0
	score_changed.emit(score)
	reset_lives()


## Прибавить очки (например, за жетон)
func add_score(amount: int) -> void:
	score += amount
	score_changed.emit(score)


## Отнять одну жизнь. Если жизни кончились — уровень заново
func lose_life() -> void:
	lives -= 1
	lives_changed.emit(lives)
	if lives <= 0:
		reset_lives()
		# Жетоны появятся снова, поэтому счёт откатываем
		score = level_start_score
		score_changed.emit(score)
		# Откладываем перезапуск, чтобы не менять сцену посреди физики
		get_tree().reload_current_scene.call_deferred()


## Снова полный запас жизней
func reset_lives() -> void:
	lives = MAX_LIVES
	lives_changed.emit(lives)
