extends Node

signal lives_changed(lives: int)
signal score_changed(score: int)

## Сколько жизней даётся на уровень
const MAX_LIVES: int = 3

var lives: int = MAX_LIVES
var score: int = 0


## Отнять одну жизнь. Если жизни кончились — уровень заново
func lose_life() -> void:
	lives -= 1
	lives_changed.emit(lives)
	if lives <= 0:
		reset_lives()
		# Откладываем перезапуск, чтобы не менять сцену посреди физики
		get_tree().reload_current_scene.call_deferred()


## Снова полный запас жизней
func reset_lives() -> void:
	lives = MAX_LIVES
	lives_changed.emit(lives)
