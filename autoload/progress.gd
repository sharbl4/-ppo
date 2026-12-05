extends Node
## Прогресс игрока между запусками: кошелёк жетонов, рекорды уровней, покупки
## и надетый скин, выполненные действия обучения. Хранится в save.json (через SaveStore).
##
## Как пользоваться: Progress.wallet_tokens — кошелёк; Progress.get_record(путь) —
## рекорд уровня; Progress.buy(id) / is_owned(id) — покупки по каталогу ShopCatalog;
## Progress.equip_skin(id) и equipped_skin — скин героя; Progress.mark_done(&"jump") —
## действие обучения выполнено; Progress.reset() — сбросить прогресс (настройки остаются).

## Игрок впервые выполнил действие из обучения (прыжок, жетон…) — подсказка закрывается
signal hint_done(action: StringName)
## Флаги подсказок стёрты (сброс прогресса или «показать заново») — зоны проверяют себя заново
signal hints_reset
## В кошельке стало другое число жетонов (жетон, покупка, сброс, загрузка) — кошельки на экране
signal wallet_changed(tokens: int)

## Поля в save.json
const WALLET_KEY: String = "wallet_tokens"
const RECORDS_KEY: String = "records"
const COMPLETED_LEVELS_KEY: String = "completed_levels"
const PURCHASES_KEY: String = "purchases"
const HINTS_KEY: String = "hints_done"
const SKIN_KEY: String = "skin"

## Жетоны метро в кошельке
var wallet_tokens: int = 0:
	set(value):
		if value == wallet_tokens:
			return
		wallet_tokens = value
		wallet_changed.emit(value)
var _held_tokens: int = 0
## Рекорды уровней: путь сцены уровня -> {"time": секунды, "score": очки}
var records: Dictionary = {}
var _completed_levels: Dictionary = {}
## Сюжетные предметы хранятся по уникальному id, повтор главы не дублирует билет.
var story_items: Dictionary = {}
## Покупки в магазине: id товара из ShopCatalog -> true (бесплатные сюда не пишутся)
var purchases: Dictionary = {}
## Надетый скин (id из ShopCatalog)
var equipped_skin: String = ShopCatalog.DEFAULT_SKIN
## Действия обучения, которые игрок уже выполнил хотя бы раз: имя -> true
var hints_done: Dictionary = {}
var editor_access: bool = false
var campus_editor_completed: bool = false


func _ready() -> void:
	SaveStore.loaded.connect(_on_save_loaded)
	SaveStore.saving.connect(_on_save_saving)
	_on_save_loaded()


## Положить жетоны в кошелёк (на диск не пишет — для этого SaveStore.save())
func add_to_wallet(amount: int) -> void:
	wallet_tokens += amount


## Временная потеря внутри сцены. При сохранении жетон остаётся у игрока.
func hold_token() -> bool:
	if wallet_tokens <= 0:
		return false
	_held_tokens += 1
	wallet_tokens -= 1
	return true


func return_held_token() -> void:
	if _held_tokens > 0:
		_held_tokens -= 1
		wallet_tokens += 1


## Записать рекорд уровня, если он лучше. Время и счёт — по отдельности.
## Возвращает, что побито: {"time": bool, "score": bool}
func update_record(level_path: String, time: float, level_score: int) -> Dictionary:
	var result: Dictionary = {"time": false, "score": false}
	var record: Dictionary = records.get(level_path, {})
	if not record.has("time") or time < record["time"]:
		record["time"] = time
		result["time"] = true
	if not record.has("score") or level_score > record["score"]:
		record["score"] = level_score
		result["score"] = true
	records[level_path] = record
	return result


## Рекорд уровня: {"time": секунды, "score": очки}. Нет рекорда — пустой словарь
func get_record(level_path: String) -> Dictionary:
	return records.get(level_path, {}).duplicate()


## Засчитать финиш даже без рекорда. Записывается вместе с остальными итогами.
func mark_level_completed(level_path: String) -> void:
	if not level_path.is_empty():
		_completed_levels[level_path] = true


## В старых сохранениях прохождение отмечено только рекордом.
func is_level_completed(level_path: String) -> bool:
	return _completed_levels.has(level_path) or records.has(level_path)


func grant_story_item(id: String, item: Dictionary) -> bool:
	if story_items.has(id):
		return false
	story_items[id] = item.duplicate(true)
	SaveStore.save()
	return true


func complete_campus_editor() -> void:
	editor_access = true
	campus_editor_completed = true
	SaveStore.save()


## Действие из обучения выполнено (впервые — запоминаем на диске и сообщаем).
## Зовут герой, враги, жетоны и т.п.: jump, short_jump, long_jump, run, stomp,
## token, coffee, glide, checkpoint, ride; manhole — зона подсказки сама
func mark_done(action: StringName) -> void:
	if hints_done.has(action):
		return
	hints_done[action] = true
	SaveStore.save()
	hint_done.emit(action)


## Есть ли товар у игрока: куплен или бесплатный (цена 0). Товары «скоро» — нет
func is_owned(id: String) -> bool:
	var item: Dictionary = ShopCatalog.find(id)
	if item.is_empty() or item.get("soon", false):
		return false
	return item["price"] == 0 or purchases.has(id)


## Можно ли купить скин: он ещё не куплен, жетонов хватает
func can_buy(id: String) -> bool:
	var item: Dictionary = ShopCatalog.find(id)
	if item.get("type") != ShopCatalog.SKIN or item.get("soon", false) or is_owned(id):
		return false
	return wallet_tokens >= item["price"]


## Купить товар: жетоны списываются и покупка пишется на диск только при успехе.
## false — купить нельзя (см. can_buy), кошелёк не тронут
func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	var balance: int = wallet_tokens - ShopCatalog.find(id)["price"]
	var owned: Dictionary = purchases.duplicate()
	owned[id] = true
	if not SaveStore.save({WALLET_KEY: balance + _held_tokens, PURCHASES_KEY: owned}):
		return false
	purchases = owned
	wallet_tokens = balance
	return true


## Надеть скин (только свой). false — не скин или не куплен
func equip_skin(id: String) -> bool:
	if ShopCatalog.find(id).get("type") != ShopCatalog.SKIN or not is_owned(id):
		return false
	if equipped_skin == id:
		return true
	if not SaveStore.save({SKIN_KEY: id}):
		return false
	equipped_skin = id
	return true


## Выполнено ли действие обучения
func is_done(action: StringName) -> bool:
	return hints_done.has(action)


## «Показать подсказки заново»: забыть выполненные действия (остальное не трогаем)
func reset_hints() -> void:
	hints_done = {}
	SaveStore.save()
	hints_reset.emit()


## Сбросить прогресс: рекорды, кошелёк, покупки (скин — снова «Студент») и выполненные
## подсказки. Настройки остаются
func reset() -> void:
	records = {}
	story_items = {}
	SaveStore.data.erase("story_checkpoint")
	_completed_levels = {}
	_held_tokens = 0
	wallet_tokens = 0
	purchases = {}
	equipped_skin = ShopCatalog.DEFAULT_SKIN
	hints_done = {}
	editor_access = false
	campus_editor_completed = false
	SaveStore.save()
	hints_reset.emit()


## Читаем прогресс из файла. Чего нет или что испорчено — пусто
func _on_save_loaded() -> void:
	story_items = SaveStore.get_dictionary("story_items").duplicate(true)
	campus_editor_completed = SaveStore.data.get("campus_editor_completed", false) == true
	editor_access = campus_editor_completed or SaveStore.data.get("editor_access", false) == true
	wallet_tokens = maxi(0, _read_count(SaveStore.data.get(WALLET_KEY, 0)) - _held_tokens)
	records = _read_records(SaveStore.get_dictionary(RECORDS_KEY))
	_completed_levels = _read_flags(SaveStore.get_dictionary(COMPLETED_LEVELS_KEY), false)
	purchases = _read_flags(SaveStore.get_dictionary(PURCHASES_KEY), false)
	hints_done = _read_flags(SaveStore.get_dictionary(HINTS_KEY), true)
	equipped_skin = ShopCatalog.DEFAULT_SKIN
	var skin: Variant = SaveStore.data.get(SKIN_KEY)
	if skin is String and ShopCatalog.find(skin).get("type") == ShopCatalog.SKIN and is_owned(skin):
		equipped_skin = skin


func _on_save_saving() -> void:
	SaveStore.data["story_items"] = story_items
	SaveStore.data["editor_access"] = editor_access
	SaveStore.data["campus_editor_completed"] = campus_editor_completed
	SaveStore.data[WALLET_KEY] = wallet_tokens + _held_tokens
	SaveStore.data[RECORDS_KEY] = records
	SaveStore.data[COMPLETED_LEVELS_KEY] = _completed_levels
	SaveStore.data[PURCHASES_KEY] = purchases
	SaveStore.data[HINTS_KEY] = hints_done
	SaveStore.data[SKIN_KEY] = equipped_skin


## Целое число не меньше 0 (в JSON все числа дробные), иначе 0
func _read_count(value: Variant) -> int:
	if value is float and value >= 0.0 and value == floorf(value):
		return int(value)
	return 0


## Рекорды: испорченные записи пропускаем
func _read_records(saved: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for level_path: Variant in saved:
		var entry: Variant = saved[level_path]
		if not level_path is String or not entry is Dictionary:
			continue
		var record: Dictionary = {}
		var time: Variant = entry.get("time")
		if time is float and time > 0.0:
			record["time"] = time
		var level_score: Variant = entry.get("score")
		if level_score is float and level_score >= 0.0 and level_score == floorf(level_score):
			record["score"] = int(level_score)
		if not record.is_empty():
			result[level_path] = record
	return result


## Флаги «ключ -> true»: испорченные записи пропускаем. as_names — ключи как StringName
func _read_flags(saved: Dictionary, as_names: bool) -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in saved:
		if key is String and saved[key] is bool and saved[key]:
			result[StringName(key) if as_names else key] = true
	return result
