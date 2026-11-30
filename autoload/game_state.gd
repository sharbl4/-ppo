extends Node
## Состояние текущей игры: жизни, счёт, жетоны за уровень, бонусы, чекпоинт,
## таймер прохождения, пауза и переходы между сценами (сами анимации переходов — UiRouter).
##
## Что хранится между запусками (кошелёк, рекорды, подсказки) — в Progress,
## настройки — в Settings, файл сохранения — в SaveStore.

## Изменилось число жизней
signal lives_changed(lives: int)
## Изменился счёт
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
## Игра встала на паузу (кнопка, Escape или приложение ушло в фон)
signal game_paused
## Пауза снята («Продолжить»)
signal game_resumed

## Сколько жизней даётся на уровень
const MAX_LIVES: int = 3
## Сколько очков за каждую оставшуюся жизнь на финише
const LIFE_BONUS: int = 10
## Скорость игры по умолчанию (см. game_speed)
const DEFAULT_GAME_SPEED: float = 1.2
## Сколько миллисекунд вибрировать при потере жизни
const VIBRATION_MS: int = 200
## Действия движения: на паузе их надо отпустить, иначе движение залипнет
const MOVE_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"jump", &"touch_jump", &"crouch"]

## Можно ставить паузу, пока игрок управляет героем, даже без таймера.
var _playable_without_timer: bool = false

## Жизни на текущем уровне
var lives: int = MAX_LIVES
## Счёт за всю игру (с начала — reset_game)
var score: int = 0
## Счёт на начало уровня: к нему откатываемся, если жизни кончились
var level_start_score: int = 0
## Жетоны за текущую попытку уровня. В кошелёк (Progress) попадают только на финише
var level_tokens: int = 0
## Чекпоинт (последняя зажжённая кофейня): сюда герой возвращается после ямы
var checkpoint: Vector2 = Vector2.ZERO
var has_checkpoint: bool = false
## Итоги последнего пройденного уровня — для экранов итогов и победы
var last_level_tokens: int = 0
var last_life_bonus: int = 0
## Время прохождения (настоящие секунды) и очки за уровень вместе с бонусом за жизни
var last_level_time: float = 0.0
var last_level_score: int = 0
## Побиты ли рекорды уровня (время и счёт по отдельности)
var last_new_time_record: bool = false
var last_new_score_record: bool = false
## Попытку проходили с отладочной скоростью — рекорд не засчитан
var last_debug_tuned: bool = false
## Источник текущего (последнего запущенного) уровня: путь .tscn или .json.
## Ставит уровень (level.gd) при входе в дерево; по нему финиш пишет рекорд
var current_level_path: String = ""
## Путь сцены пройденного уровня — по нему экран итогов берёт рекорд и название
var last_level_path: String = ""
## Следующий уровень после пройденного (пусто — дальше финал)
var last_next_level: String = ""
var chapter_handoff: Dictionary = {}
## Общее время прохождения: настоящие секунды всех пройденных за игру уровней
## (с начала игры — reset_game). Показывает экран победы
var run_time: float = 0.0
## Таймер прохождения: настоящие секунды с начала уровня (game_speed не влияет).
## Идёт в _physics_process, поэтому на паузе и на экране проигрыша стоит сам
var level_time: float = 0.0
var timer_running: bool = false
var timer_held: bool = false
## Стоим на паузе (экран паузы открыт). Проигрыш — это не пауза
var paused_by_player: bool = false
## Активные бонусы: имя бонуса -> сколько секунд ещё осталось (игровых)
var bonuses: Dictionary[StringName, float] = {}
## Скорость игры: 1.0 — по часам, 1.2 — на 20% быстрее. Уровень (level.gd) ставит её
## в Engine.time_scale при старте. Всё время в игре (бонусы, неуязвимость) — игровое:
## при 1.2 бонус короче в реальности, но герой с ним пробегает то же расстояние
var game_speed: float = DEFAULT_GAME_SPEED
## Множитель скорости бега героя (только бег, не темп игры). Только для отладки:
## крутится клавишами (ui/hud/debug_speed.gd), в игре всегда 1.0 — скорость задаёт player.speed
var run_speed_multiplier: float = 1.0

## За эту попытку крутили отладочную скорость (game_speed или бег не по умолчанию)
var _debug_tuned: bool = false


## Отсчитываем время бонусов и таймер прохождения
func _physics_process(delta: float) -> void:
	if timer_running and not timer_held:
		# delta — игровые секунды, делим на темп и получаем настоящие
		level_time += delta / Engine.time_scale
		if not is_equal_approx(game_speed, DEFAULT_GAME_SPEED) \
				or not is_equal_approx(run_speed_multiplier, 1.0):
			_debug_tuned = true
	# keys() — копия, поэтому удалять из словаря внутри цикла можно
	for id: StringName in bonuses.keys():
		bonuses[id] -= delta
		if bonuses[id] <= 0.0:
			remove_bonus(id)


## Начать уровень: запомнить счёт и восстановить жизни
func start_level() -> void:
	level_start_score = score
	set_level_tokens(0)
	clear_checkpoint()
	clear_bonuses()
	reset_lives()


## Герой дошёл до финиша: бонус за жизни, жетоны в кошелёк, рекорды, сохранение.
## level_path — путь сцены уровня (ключ рекорда)
func finish_level(level_path: String) -> void:
	stop_timer()
	last_life_bonus = lives * LIFE_BONUS
	add_score(last_life_bonus)
	last_level_tokens = level_tokens
	Progress.add_to_wallet(level_tokens)
	last_level_time = level_time
	last_level_score = score - level_start_score
	last_debug_tuned = _debug_tuned
	last_level_path = level_path
	run_time += level_time
	Progress.mark_level_completed(level_path)
	_update_record(level_path)
	SaveStore.save()
	start_level()


## Таймер с нуля: новый запуск уровня или «Заново» (сцена уровня загружается снова)
func start_timer() -> void:
	timer_held = false
	_playable_without_timer = false
	level_time = 0.0
	_debug_tuned = false
	timer_running = true
	Settings.set_game_active(true)


## Ушли с уровня (в меню и т.п.) — таймер больше не идёт
func stop_timer() -> void:
	timer_held = false
	timer_running = false
	_playable_without_timer = false
	Settings.set_game_active(false)


## Пройденный сюжетный уровень может оставить героя в доступной для прогулки сцене.
func enter_untimed_play() -> void:
	timer_running = false
	_playable_without_timer = true
	Settings.set_game_active(true)


## Время в виде мм:сс.д (десятые секунды)
func format_time(seconds: float) -> String:
	var tenths: int = floori(seconds * 10.0)
	return "%02d:%02d.%d" % [floori(tenths / 600.0), floori(tenths / 10.0) % 60, tenths % 10]


## Новая игра с нуля: счёт и жизни как в начале
func reset_game() -> void:
	score = 0
	level_start_score = 0
	run_time = 0.0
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
	if Settings.vibration and Settings.can_vibrate():
		Input.vibrate_handheld(VIBRATION_MS)
	life_lost.emit()
	if lives <= 0:
		_release_actions()
		Settings.set_game_active(false)
		get_tree().paused = true
		# Счёт пока не откатываем — его покажет экран проигрыша
		game_over.emit()


## Можно ли сейчас поставить паузу: игрок ещё на уровне, жизни есть
## и игра не стоит. На экранах проигрыша и победы, в меню — нельзя
func can_pause() -> bool:
	return (timer_running or _playable_without_timer) and lives > 0 and not get_tree().paused


## Пауза: игра и таймер стоят, кнопки отпускаются
func pause_game() -> void:
	if not can_pause():
		return
	_release_actions()
	get_tree().paused = true
	paused_by_player = true
	Settings.set_game_active(false)
	game_paused.emit()


## Продолжить после паузы
func resume_game() -> void:
	if not paused_by_player:
		return
	paused_by_player = false
	get_tree().paused = false
	Settings.set_game_active(true)
	game_resumed.emit()


## Перезапустить текущий уровень (после проигрыша или с паузы)
func restart_level() -> void:
	var level := get_tree().current_scene
	if is_instance_valid(level) and level.has_method("restart_checkpoint"):
		var payload: Dictionary = level.restart_checkpoint()
		if not payload.is_empty():
			payload["path"] = current_level_path
			chapter_handoff = payload
	get_tree().paused = false
	paused_by_player = false
	# Жетоны появятся снова, поэтому счёт откатываем
	score = level_start_score
	score_changed.emit(score)
	# Жетоны за попытку сгорают, иначе их можно фармить перезапуском
	set_level_tokens(0)
	clear_checkpoint()
	clear_bonuses()
	reset_lives()
	# Тот же уровень заново — под шторкой (UiRouter)
	UiRouter.reload()


## Перейти на уровень дальше по игре (с экрана итогов). Отладочная скорость
## (game_speed, бег) держится, как при «Заново», — в отличие от go_to_scene
func change_level(path: String, seamless: bool = false) -> void:
	get_tree().paused = false
	paused_by_player = false
	UiRouter.go(path, false, seamless)


## «Заново» с экрана итогов: пройденный уровень ещё раз. Счёт и общее время
## откатываются к началу уровня, жетоны остаются в кошельке, рекорды — на месте
func replay_last_level() -> void:
	score -= last_level_score
	level_start_score = score
	score_changed.emit(score)
	run_time = maxf(run_time - last_level_time, 0.0)
	change_level(last_level_path)


## Перейти на другую сцену (меню, уровень) — с анимацией перехода (UiRouter).
## back — это «Назад»: экран уезжает в обратную сторону. Пауза снимается
func go_to_scene(path: String, back: bool = false) -> void:
	chapter_handoff.clear()
	Settings.set_game_active(false)
	get_tree().paused = false
	paused_by_player = false
	# Незачисленные жетоны и чекпоинт не уносим с собой (например, в меню)
	set_level_tokens(0)
	clear_checkpoint()
	clear_bonuses()
	# Скорость, накрученную отладочными клавишами, тоже сбрасываем
	game_speed = DEFAULT_GAME_SPEED
	run_speed_multiplier = 1.0
	UiRouter.go(path, back)


func take_chapter_handoff(path: String) -> Dictionary:
	if chapter_handoff.get("path") != path:
		return {}
	var payload: Dictionary = chapter_handoff
	chapter_handoff = {}
	return payload


## Снова полный запас жизней
func reset_lives() -> void:
	lives = MAX_LIVES
	lives_changed.emit(lives)


## Восстановить жизнь; сюжетная награда может временно добавить ещё одно сердце.
func restore_life(allow_extra: bool = false) -> void:
	var maximum: int = MAX_LIVES + int(allow_extra)
	if lives < maximum:
		lives += 1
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
	for id: StringName in bonuses.keys():
		remove_bonus(id)


func remove_bonus(id: StringName) -> void:
	if bonuses.erase(id):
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


## Жетоны за уровень (HUD узнаёт по сигналу tokens_changed)
func set_level_tokens(value: int) -> void:
	level_tokens = value
	tokens_changed.emit(level_tokens)


## Отпустить кнопки движения: на паузе отпускание не дойдёт, и движение залипнет
func _release_actions() -> void:
	for action: StringName in MOVE_ACTIONS:
		Input.action_release(action)


## Рекорд уровня в Progress. С отладочной скоростью рекорд не пишется
func _update_record(level_path: String) -> void:
	last_new_time_record = false
	last_new_score_record = false
	if _debug_tuned:
		return
	var beaten: Dictionary = Progress.update_record(level_path, last_level_time, last_level_score)
	last_new_time_record = beaten["time"]
	last_new_score_record = beaten["score"]
