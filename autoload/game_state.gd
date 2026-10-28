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
## Игра встала на паузу (кнопка, Escape или приложение ушло в фон)
signal game_paused
## Пауза снята («Продолжить»)
signal game_resumed
## Изменилась настройка (громкость, яркость, кнопки…) — экраны подстраиваются
signal settings_changed
## Игрок впервые выполнил действие из обучения (прыжок, жетон…) — подсказка закрывается
signal hint_done(action: StringName)

## Сколько жизней даётся на уровень
const MAX_LIVES: int = 3
## Сколько очков за каждую оставшуюся жизнь на финише
const LIFE_BONUS: int = 10
## Скорость игры по умолчанию (см. game_speed)
const DEFAULT_GAME_SPEED: float = 1.2
## Громкость музыки и звуков по умолчанию (0..1)
const DEFAULT_MUSIC_VOLUME: float = 0.8
const DEFAULT_SFX_VOLUME: float = 1.0
## Сколько миллисекунд вибрировать при потере жизни
const VIBRATION_MS: int = 200
## Настройки в save.json → "settings": ключ -> [переменная, по умолчанию, минимум, максимум].
## У флажков (вкл/выкл) минимума и максимума нет. Новая настройка — строка сюда
## и переменная ниже; читается, пишется и проверяется она сама
const SETTINGS: Dictionary = {
	"master": ["master_volume", 1.0, 0.0, 1.0],
	"music": ["music_volume", DEFAULT_MUSIC_VOLUME, 0.0, 1.0],
	"sfx": ["sfx_volume", DEFAULT_SFX_VOLUME, 0.0, 1.0],
	"mute": ["muted", false],
	"brightness": ["brightness", 1.0, 0.8, 1.2],
	"contrast": ["contrast", 1.0, 0.8, 1.2],
	"fullscreen": ["fullscreen", false],
	"touch_scale": ["touch_scale", 1.0, 0.8, 1.4],
	"touch_opacity": ["touch_opacity", 1.0, 0.3, 1.0],
	"left_handed": ["left_handed", false],
	"vibration": ["vibration", true],
	"show_timer": ["show_timer", true],
	"reduce_flashes": ["reduce_flashes", false],
	"show_hints": ["show_hints", true],
}
## Слой яркости и контраста поверх всего экрана
const SCREEN_FILTER: PackedScene = preload("res://ui/components/screen_filter.tscn")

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
# Время прохождения (настоящие секунды) и очки за уровень вместе с бонусом за жизни
var last_level_time: float = 0.0
var last_level_score: int = 0
# Побиты ли рекорды уровня (время и счёт по отдельности)
var last_new_time_record: bool = false
var last_new_score_record: bool = false
# Попытку проходили с отладочной скоростью — рекорд не засчитан
var last_debug_tuned: bool = false
# Путь сцены пройденного уровня — по нему экран итогов берёт рекорд и название
var last_level_path: String = ""
# Следующий уровень после пройденного (пусто — дальше финал)
var last_next_level: String = ""
# Общее время прохождения: настоящие секунды всех пройденных за игру уровней
# (с начала игры — reset_game). Показывает экран победы
var run_time: float = 0.0
# Таймер прохождения: настоящие секунды с начала уровня (game_speed не влияет).
# Идёт в _physics_process, поэтому на паузе и на экране проигрыша стоит сам
var level_time: float = 0.0
var timer_running: bool = false
# Стоим на паузе (экран паузы открыт). Проигрыш — это не пауза
var paused_by_player: bool = false
# За эту попытку крутили отладочную скорость (game_speed или бег не по умолчанию)
var debug_tuned: bool = false
# Рекорды уровней: путь сцены уровня -> {"time": секунды, "score": очки}.
# Хранятся в save.json рядом с кошельком
var records: Dictionary = {}
# Покупки в магазине: что куплено (например, путь бонусного уровня) -> true.
# Хранятся в save.json. Магазина пока нет — задел
var purchases: Dictionary = {}
# Активные бонусы: имя бонуса -> сколько секунд ещё осталось (игровых)
var bonuses: Dictionary[StringName, float] = {}
## Скорость игры: 1.0 — по часам, 1.2 — на 20% быстрее. Уровень (level.gd) ставит её
## в Engine.time_scale при старте. Всё время в игре (бонусы, неуязвимость) — игровое:
## при 1.2 бонус короче в реальности, но герой с ним пробегает то же расстояние
var game_speed: float = DEFAULT_GAME_SPEED
# Настройки (см. SETTINGS). Меняются на экране настроек, хранятся в save.json.
# Громкость 0..1: общая, музыка, звуки; «без звука» глушит всё
var master_volume: float = 1.0
var music_volume: float = DEFAULT_MUSIC_VOLUME
var sfx_volume: float = DEFAULT_SFX_VOLUME
var muted: bool = false
# Яркость и контраст картинки, 1.0 — как есть
var brightness: float = 1.0
var contrast: float = 1.0
# Полный экран (только на ПК)
var fullscreen: bool = false
# Сенсорные кнопки: размер (1.0 — обычный), непрозрачность, кнопки зеркально для левши
var touch_scale: float = 1.0
var touch_opacity: float = 1.0
var left_handed: bool = false
# Вибрация при потере жизни (если телефон умеет)
var vibration: bool = true
# Таймер прохождения в HUD
var show_timer: bool = true
# «Меньше вспышек»: без вспышки туриста, без мигания героя и крыльев
var reduce_flashes: bool = false
# Обучающие подсказки (зоны hint_zone): показывать, пока действие не выполнено
var show_hints: bool = true
# Какие действия обучения игрок уже выполнил хотя бы раз: имя -> true.
# Хранится в save.json; подсказка по выполненному действию больше не показывается
var hints_done: Dictionary = {}
# Слой яркости и контраста (создаём сами в _ready)
var screen_filter: CanvasLayer
## Множитель скорости бега героя (только бег, не темп игры). Только для отладки:
## крутится клавишами (ui/hud/debug_speed.gd), в игре всегда 1.0 — скорость задаёт player.speed
var run_speed_multiplier: float = 1.0


func _ready() -> void:
	screen_filter = SCREEN_FILTER.instantiate()
	add_child(screen_filter)
	load_wallet()
	load_records()
	load_purchases()
	load_hints()
	load_settings()


## Отсчитываем время бонусов и таймер прохождения
func _physics_process(delta: float) -> void:
	if timer_running:
		# delta — игровые секунды, делим на темп и получаем настоящие
		level_time += delta / Engine.time_scale
		if not is_equal_approx(game_speed, DEFAULT_GAME_SPEED) 				or not is_equal_approx(run_speed_multiplier, 1.0):
			debug_tuned = true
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


## Герой дошёл до финиша: бонус за жизни, жетоны в кошелёк, рекорды, сохранение.
## level_path — путь сцены уровня (ключ рекорда)
func finish_level(level_path: String) -> void:
	timer_running = false
	last_life_bonus = lives * LIFE_BONUS
	add_score(last_life_bonus)
	last_level_tokens = level_tokens
	wallet_tokens += level_tokens
	last_level_time = level_time
	last_level_score = score - level_start_score
	last_debug_tuned = debug_tuned
	last_level_path = level_path
	run_time += level_time
	update_record(level_path, last_level_time, last_level_score)
	save_game()
	start_level()


## Таймер с нуля: новый запуск уровня или «Заново» (сцена уровня загружается снова)
func start_timer() -> void:
	level_time = 0.0
	debug_tuned = false
	timer_running = true


## Ушли с уровня (в меню и т.п.) — таймер больше не идёт
func stop_timer() -> void:
	timer_running = false


## Записать рекорд уровня, если он лучше. Время и счёт — по отдельности.
## С отладочной скоростью рекорд не пишется
func update_record(level_path: String, time: float, level_score: int) -> void:
	last_new_time_record = false
	last_new_score_record = false
	if debug_tuned:
		return
	var record: Dictionary = records.get(level_path, {})
	if not record.has("time") or time < record["time"]:
		record["time"] = time
		last_new_time_record = true
	if not record.has("score") or level_score > record["score"]:
		record["score"] = level_score
		last_new_score_record = true
	records[level_path] = record


## Рекорд уровня: {"time": секунды, "score": очки}. Нет рекорда — пустой словарь
func get_record(level_path: String) -> Dictionary:
	return records.get(level_path, {}).duplicate()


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
	if vibration and can_vibrate():
		Input.vibrate_handheld(VIBRATION_MS)
	life_lost.emit()
	if lives <= 0:
		release_actions()
		get_tree().paused = true
		# Счёт пока не откатываем — его покажет экран проигрыша
		game_over.emit()


## Отпустить кнопки движения: на паузе отпускание не дойдёт, и движение залипнет
func release_actions() -> void:
	for action in ["move_left", "move_right", "jump"]:
		Input.action_release(action)


## Можно ли сейчас поставить паузу: идёт уровень (таймер запущен), жизни есть
## и игра не стоит. На экранах проигрыша и победы, в меню — нельзя
func can_pause() -> bool:
	return timer_running and lives > 0 and not get_tree().paused


## Пауза: игра и таймер стоят, кнопки отпускаются
func pause_game() -> void:
	if not can_pause():
		return
	release_actions()
	get_tree().paused = true
	paused_by_player = true
	game_paused.emit()


## Продолжить после паузы
func resume_game() -> void:
	if not paused_by_player:
		return
	paused_by_player = false
	get_tree().paused = false
	game_resumed.emit()


## Перезапустить текущий уровень (после проигрыша или с паузы)
func restart_level() -> void:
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
	# Откладываем перезапуск, чтобы не менять сцену посреди обработки
	get_tree().reload_current_scene.call_deferred()


## Перейти на уровень дальше по игре (с экрана итогов). Отладочная скорость
## (game_speed, бег) держится, как при «Заново», — в отличие от go_to_scene
func change_level(path: String) -> void:
	get_tree().paused = false
	paused_by_player = false
	get_tree().change_scene_to_file.call_deferred(path)


## «Заново» с экрана итогов: пройденный уровень ещё раз. Счёт и общее время
## откатываются к началу уровня, жетоны остаются в кошельке, рекорды — на месте
func replay_last_level() -> void:
	score -= last_level_score
	level_start_score = score
	score_changed.emit(score)
	run_time = maxf(run_time - last_level_time, 0.0)
	change_level(last_level_path)


## Перейти на другую сцену (меню, уровень). Пауза снимается
func go_to_scene(path: String) -> void:
	get_tree().paused = false
	paused_by_player = false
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


## Прочитать рекорды с диска. В старых сохранениях их нет — тогда рекордов нет.
## Испорченные записи пропускаем
func load_records() -> void:
	records = {}
	var data: Variant = read_save().get("records", {})
	if not data is Dictionary:
		return
	for level_path in data:
		var saved: Variant = data[level_path]
		if not level_path is String or not saved is Dictionary:
			continue
		var record: Dictionary = {}
		var time: Variant = saved.get("time")
		if time is float and time > 0.0:
			record["time"] = time
		# В JSON все числа дробные: счёт — целое и не меньше 0
		var level_score: Variant = saved.get("score")
		if level_score is float and level_score >= 0.0 and level_score == floorf(level_score):
			record["score"] = int(level_score)
		if not record.is_empty():
			records[level_path] = record


## Прочитать покупки с диска. Испорченные записи пропускаем
func load_purchases() -> void:
	purchases = {}
	var data: Variant = read_save().get("purchases", {})
	if not data is Dictionary:
		return
	for item in data:
		if item is String and data[item] == true:
			purchases[item] = true


## Прочитать настройки с диска. Чего нет или что испорчено — по умолчанию
func load_settings() -> void:
	var data: Variant = read_save().get("settings", {})
	if not data is Dictionary:
		data = {}
	for key in SETTINGS:
		set(SETTINGS[key][0], read_setting(key, data.get(key)))
	apply_settings()


## Значение настройки: подходящего типа и в своих пределах, иначе — по умолчанию
func read_setting(key: String, value: Variant) -> Variant:
	var info: Array = SETTINGS[key]
	var default_value: Variant = info[1]
	if default_value is bool:
		return value if value is bool else default_value
	if value is int:
		value = float(value)
	if value is float and not is_nan(value):
		return clampf(value, info[2], info[3])
	return default_value


## Поменять настройку (ключ — как в SETTINGS) и сразу применить.
## На диск не пишет — для этого save_game()
func set_setting(key: String, value: Variant) -> void:
	set(SETTINGS[key][0], read_setting(key, value))
	apply_settings()


## Текущее значение настройки по ключу из SETTINGS
func get_setting(key: String) -> Variant:
	return get(SETTINGS[key][0])


func set_music_volume(value: float) -> void:
	set_setting("music", value)


func set_sfx_volume(value: float) -> void:
	set_setting("sfx", value)


## Применить все настройки: громкость, полный экран, яркость; экраны узнают по сигналу
func apply_settings() -> void:
	apply_volumes()
	apply_fullscreen()
	screen_filter.set_levels(brightness, contrast)
	settings_changed.emit()


## Громкость на шины Master, Music и SFX (0 — шина выключена)
func apply_volumes() -> void:
	set_bus_volume(&"Master", 0.0 if muted else master_volume)
	set_bus_volume(&"Music", music_volume)
	set_bus_volume(&"SFX", sfx_volume)


func set_bus_volume(bus: StringName, value: float) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, value <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.0001)))


## Окно на весь экран или обратно. Трогаем, только если режим другой
func apply_fullscreen() -> void:
	if not can_fullscreen():
		return
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	var is_full: bool = mode == DisplayServer.WINDOW_MODE_FULLSCREEN 			or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fullscreen != is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen 				else DisplayServer.WINDOW_MODE_WINDOWED)


## Полный экран бывает только на ПК (на телефоне игра и так на весь экран)
func can_fullscreen() -> bool:
	return not OS.has_feature("mobile") and DisplayServer.get_name() != "headless"


## Вибрация: Godot умеет её на Android, iOS и в браузере.
## Про порт для Авроры не знаем — там пункт пока скрыт
func can_vibrate() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web")


## Сбросить прогресс: рекорды, кошелёк, покупки и выполненные подсказки.
## Настройки остаются
func reset_progress() -> void:
	records = {}
	wallet_tokens = 0
	purchases = {}
	hints_done = {}
	save_game()
	# Зоны подсказок на уровне (если сброс из паузы) проверят себя заново
	settings_changed.emit()


## Действие из обучения выполнено (впервые — запоминаем на диске и сообщаем).
## Зовут герой, враги, жетоны и т.п.: jump, short_jump, long_jump, run, stomp,
## token, coffee, glide, checkpoint, ride; manhole — зона подсказки сама
func mark_done(action: StringName) -> void:
	if hints_done.has(action):
		return
	hints_done[action] = true
	save_game()
	hint_done.emit(action)


func is_done(action: StringName) -> bool:
	return hints_done.has(action)


## «Показать подсказки заново»: забыть выполненные действия (остальное не трогаем)
func reset_hints() -> void:
	hints_done = {}
	save_game()
	settings_changed.emit()


## Прочитать выполненные подсказки. Испорченные записи пропускаем
func load_hints() -> void:
	hints_done = {}
	var data: Variant = read_save().get("hints_done", {})
	if not data is Dictionary:
		return
	for action in data:
		if action is String and data[action] is bool and data[action]:
			hints_done[StringName(action)] = true


## Записать кошелёк, рекорды, покупки и настройки на диск
func save_game() -> void:
	# Берём старые данные, чтобы не потерять другие поля (скины и т.п.)
	var data: Dictionary = read_save()
	data["wallet_tokens"] = wallet_tokens
	data["records"] = records
	data["purchases"] = purchases
	data["hints_done"] = hints_done
	# Настройки — поверх старых: незнакомые ключи не теряем
	var settings: Variant = data.get("settings", {})
	if not settings is Dictionary:
		settings = {}
	for key in SETTINGS:
		settings[key] = get_setting(key)
	data["settings"] = settings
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
