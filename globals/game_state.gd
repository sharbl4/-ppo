extends Node

signal lives_changed(lives: int)
signal score_changed(score: int)
## Герой потерял жизнь (птица и другие бонусы возвращаются на место)
signal life_lost
## Жизни кончились: игра на паузе, ждём «Заново» или «В меню»
signal game_over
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


## Отнять одну жизнь. Если жизни кончились — проигрыш и пауза
func lose_life() -> void:
	# Проигрыш уже был (например, два врага в одном кадре)
	if lives <= 0:
		return
	lives -= 1
	lives_changed.emit(lives)
	# Бонусы сгорают при любой потере жизни
	clear_bonuses()
	life_lost.emit()
	if lives <= 0:
		# Отпускаем кнопки: на паузе отпускание не дойдёт, и движение залипнет
		for action in ["move_left", "move_right", "jump"]:
			Input.action_release(action)
		get_tree().paused = true
		# Счёт пока не откатываем — его покажет экран проигрыша
		game_over.emit()


## Перезапустить текущий уровень после проигрыша
func restart_level() -> void:
	get_tree().paused = false
	# Жетоны появятся снова, поэтому счёт откатываем
	score = level_start_score
	score_changed.emit(score)
	clear_bonuses()
	reset_lives()
	# Откладываем перезапуск, чтобы не менять сцену посреди обработки
	get_tree().reload_current_scene.call_deferred()


## Перейти на другую сцену (меню, уровень). Пауза снимается
func go_to_scene(path: String) -> void:
	get_tree().paused = false
	clear_bonuses()
	get_tree().change_scene_to_file.call_deferred(path)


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
