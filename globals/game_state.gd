extends Node

signal lives_changed(lives: int)
signal score_changed(score: int)
## Герой потерял жизнь (птица и другие бонусы возвращаются на место)
signal life_lost
## Бонус начался или его таймер обновился до полного
signal bonus_started(id: StringName, duration: float)
## Бонус закончился или сгорел
signal bonus_ended(id: StringName)

## Сколько жизней даётся на уровень
const MAX_LIVES: int = 3

var lives: int = MAX_LIVES
var score: int = 0
# Счёт на начало уровня: к нему откатываемся, если жизни кончились
var level_start_score: int = 0
# Активные бонусы: имя бонуса -> сколько секунд ещё осталось
var bonuses: Dictionary[StringName, float] = {}


## Отсчитываем время бонусов
func _physics_process(delta: float) -> void:
	# keys() — копия, поэтому удалять из словаря внутри цикла можно
	for id in bonuses.keys():
		bonuses[id] -= delta
		if bonuses[id] <= 0.0:
			bonuses.erase(id)
			bonus_ended.emit(id)


## Начать уровень: запомнить счёт и восстановить жизни
func start_level() -> void:
	level_start_score = score
	clear_bonuses()
	reset_lives()


## Новая игра с нуля: счёт и жизни как в начале
func reset_game() -> void:
	score = 0
	level_start_score = 0
	score_changed.emit(score)
	clear_bonuses()
	reset_lives()


## Прибавить очки (например, за жетон)
func add_score(amount: int) -> void:
	score += amount
	score_changed.emit(score)


## Отнять одну жизнь. Если жизни кончились — уровень заново
func lose_life() -> void:
	lives -= 1
	lives_changed.emit(lives)
	# Бонусы сгорают при любой потере жизни
	clear_bonuses()
	life_lost.emit()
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


## Включить бонус на duration секунд. Если он уже есть — таймер снова полный
func add_bonus(id: StringName, duration: float) -> void:
	bonuses[id] = duration
	bonus_started.emit(id, duration)


## Действует ли сейчас бонус
func has_bonus(id: StringName) -> bool:
	return bonuses.has(id)


## Сколько секунд осталось у бонуса (0, если его нет)
func get_bonus_time(id: StringName) -> float:
	return bonuses.get(id, 0.0)


## Убрать все бонусы
func clear_bonuses() -> void:
	for id in bonuses.keys():
		bonuses.erase(id)
		bonus_ended.emit(id)
