extends Node

signal lives_changed(lives: int)
signal score_changed(score: int)
## Изменилось число жетонов за уровень
signal tokens_changed(level_tokens: int)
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
## Сколько очков за каждую оставшуюся жизнь на финише
const LIFE_BONUS: int = 10
## Скорость игры по умолчанию (см. game_speed)
const DEFAULT_GAME_SPEED: float = 1.2

## Файл сохранения (тесты подставляют свой)
var save_path: String = "user://save.json"

var lives: int = MAX_LIVES
var score: int = 0
# Счёт на начало уровня: к нему откатываемся, если жизни кончились
var level_start_score: int = 0
# Жетоны метро — отдельная валюта. Всего в кошельке (хранится на диске)
var wallet_tokens: int = 0
# Жетоны за текущую попытку уровня. В кошелёк попадают только на финише
var level_tokens: int = 0
# Чекпоинт (последняя зажжённая кофейня): сюда герой возвращается после ямы
var checkpoint: Vector2 = Vector2.ZERO
var has_checkpoint: bool = false
# Итоги последнего пройденного уровня — для экрана победы
var last_level_tokens: int = 0
var last_life_bonus: int = 0
# Активные бонусы: имя бонуса -> сколько секунд ещё осталось (игровых)
var bonuses: Dictionary[StringName, float] = {}
## Скорость игры: 1.0 — по часам, 1.2 — на 20% быстрее. Уровень (level.gd) ставит её
## в Engine.time_scale при старте. Всё время в игре (бонусы, неуязвимость) — игровое:
## при 1.2 бонус короче в реальности, но герой с ним пробегает то же расстояние
var game_speed: float = DEFAULT_GAME_SPEED
## Множитель скорости бега героя (только бег, не темп игры). Только для отладки:
## крутится клавишами (ui/debug_speed.gd), в игре всегда 1.0 — скорость задаёт player.speed
var run_speed_multiplier: float = 1.0


func _ready() -> void:
	load_wallet()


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
	set_level_tokens(0)
	clear_checkpoint()
	clear_bonuses()
	reset_lives()


## Герой дошёл до финиша: бонус за жизни, жетоны в кошелёк, сохранение
func finish_level() -> void:
	last_life_bonus = lives * LIFE_BONUS
	add_score(last_life_bonus)
	last_level_tokens = level_tokens
	wallet_tokens += level_tokens
	save_wallet()
	start_level()


## Новая игра с нуля: счёт и жизни как в начале
func reset_game() -> void:
	score = 0
	level_start_score = 0
	score_changed.emit(score)
	set_level_tokens(0)
	clear_checkpoint()
	clear_bonuses()
	reset_lives()


## Прибавить очки (например, за врага)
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
	# Жетоны за попытку сгорают, иначе их можно фармить перезапуском
	set_level_tokens(0)
	clear_checkpoint()
	clear_bonuses()
	reset_lives()
	# Откладываем перезапуск, чтобы не менять сцену посреди обработки
	get_tree().reload_current_scene.call_deferred()


## Перейти на другую сцену (меню, уровень). Пауза снимается
func go_to_scene(path: String) -> void:
	get_tree().paused = false
	# Незачисленные жетоны и чекпоинт не уносим с собой (например, в меню)
	set_level_tokens(0)
	clear_checkpoint()
	clear_bonuses()
	# Скорость, накрученную отладочными клавишами, тоже сбрасываем
	game_speed = DEFAULT_GAME_SPEED
	run_speed_multiplier = 1.0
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


## Запомнить чекпоинт (кофейню)
func set_checkpoint(pos: Vector2) -> void:
	checkpoint = pos
	has_checkpoint = true


## Забыть чекпоинт: герой снова появляется на старте уровня
func clear_checkpoint() -> void:
	has_checkpoint = false


## Подобрали жетон: пока только в счётчик уровня
func add_tokens(amount: int) -> void:
	set_level_tokens(level_tokens + amount)


func set_level_tokens(value: int) -> void:
	level_tokens = value
	tokens_changed.emit(level_tokens)


## Прочитать кошелёк с диска. Нет файла или он испорчен — кошелёк пустой
func load_wallet() -> void:
	var data: Dictionary = read_save()
	var value: Variant = data.get("wallet_tokens", 0)
	# В JSON все числа дробные, поэтому проверяем, что это целое и не меньше 0
	if value is float and value >= 0.0 and value == floorf(value):
		wallet_tokens = int(value)
	else:
		wallet_tokens = 0


## Записать кошелёк на диск
func save_wallet() -> void:
	# Берём старые данные, чтобы не потерять другие поля (скины и т.п.)
	var data: Dictionary = read_save()
	data["wallet_tokens"] = wallet_tokens
	var file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "	"))


## Прочитать файл сохранения в словарь. Если что-то не так — пустой словарь.
## JSON, а не ConfigFile: ConfigFile пишет ошибку в консоль на испорченном файле
func read_save() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return {}
	var json: JSON = JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	return json.data
