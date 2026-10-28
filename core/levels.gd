class_name Levels
extends RefCounted

## Список уровней игры — один на всё: из него строится экран выбора уровня,
## и по нему же финиш выбирает следующий уровень (следующий основной по порядку).
## Новый уровень — строка сюда. next_level у финиша заполнять не нужно: это только
## переопределение порядка (check_level предупредит, если оно расходится со списком).
##   path     — сцена уровня (по ней же хранится рекорд)
##   title    — название на карточке
##   district — округ Омска
##   kind     — "main" (основной: открывается прохождением предыдущего основного)
##              или "bonus" (бонусный: открывается покупкой в магазине)
##   wip      — необязательно: true — уровень в работе. В обычной сборке он как
##              несделанный («в разработке», не сыграть, финиш его пропускает),
##              в отладочной — играбелен с пометкой «в работе». Готов — убери флаг
## Сцены ещё нет на диске — карточка «в разработке».

## Пока всё открыто: замки включим, когда будут уровни и магазин
const ALL_UNLOCKED: bool = true

const LIST: Array[Dictionary] = [
	{"path": "res://levels/sandbox/level_sandbox.tscn", "title": "Песочница",
			"district": "Тренировочный двор", "kind": "main"},
	{"path": "res://levels/main/level_01_central.tscn", "title": "Любинский проспект",
			"district": "Центральный округ", "kind": "main", "wip": true},
	{"path": "res://levels/main/level_02_soviet.tscn", "title": "Нефтяники",
			"district": "Советский округ", "kind": "main"},
	{"path": "res://levels/main/level_03_kirov.tscn", "title": "Левый берег",
			"district": "Кировский округ", "kind": "main"},
	{"path": "res://levels/main/level_metro.tscn", "title": "Омское метро",
			"district": "Секретный уровень", "kind": "bonus"},
]

## Отладка: открыть все уровни до выхода из игры (клавиша U на выборе уровня,
## только в отладочной сборке). Работает и при ALL_UNLOCKED = false
static var debug_unlock_all: bool = false
## Уровни в работе (wip) играбельны: в отладочной сборке — да, в обычной — нет.
## Тесты и check_level переключают, чтобы проверить обе сборки
static var show_wip: bool = OS.is_debug_build()


## Номер уровня в списке по пути сцены. Нет в списке — −1
static func find(path: String) -> int:
	for i in LIST.size():
		if LIST[i]["path"] == path:
			return i
	return -1


## Следующий основной уровень после path строго по порядку списка (есть файл или нет).
## После бонусного, последнего основного или уровня не из списка — пусто
static func next_in_list(path: String) -> String:
	var index: int = find(path)
	if index < 0 or LIST[index]["kind"] != "main":
		return ""
	for i in range(index + 1, LIST.size()):
		if LIST[i]["kind"] == "main":
			return LIST[i]["path"]
	return ""


## Куда идти после финиша path: следующий основной, который можно сыграть (is_available;
## несделанные пропускаем). Нет такого — пусто: дальше финал
static func next_main(path: String) -> String:
	var index: int = find(path)
	if index < 0 or LIST[index]["kind"] != "main":
		return ""
	for i in range(index + 1, LIST.size()):
		if LIST[i]["kind"] == "main" and is_available(i):
			return LIST[i]["path"]
	return ""


## Первый основной уровень, который можно сыграть, — с него начинается игра
static func first_main() -> String:
	for i in LIST.size():
		if LIST[i]["kind"] == "main" and is_available(i):
			return LIST[i]["path"]
	return LIST[0]["path"]


## Сцена уровня уже есть (иначе — «в разработке»)
static func exists(index: int) -> bool:
	return ResourceLoader.exists(LIST[index]["path"])


## Уровень в работе (флаг wip в списке)
static func is_wip(index: int) -> bool:
	return LIST[index].get("wip", false)


## Уровень готов: сцена есть и он не в работе
static func is_ready(index: int) -> bool:
	return exists(index) and not is_wip(index)


## Уровень можно сыграть в этой сборке (замки — отдельно, is_unlocked): готов,
## или в работе, но сборка отладочная (show_wip)
static func is_available(index: int) -> bool:
	return exists(index) and (show_wip or not is_wip(index))


## Уровень пройден: на финише записан рекорд
static func is_completed(index: int) -> bool:
	return not Progress.get_record(LIST[index]["path"]).is_empty()


## Можно ли играть: основной — если пройден предыдущий основной (первый открыт всегда),
## бонусный — если куплен
static func is_unlocked(index: int) -> bool:
	if ALL_UNLOCKED or debug_unlock_all:
		return true
	var level: Dictionary = LIST[index]
	if level["kind"] == "bonus":
		return Progress.is_owned(ShopCatalog.level_item(level["path"]))
	for i in range(index - 1, -1, -1):
		if LIST[i]["kind"] == "main":
			return is_completed(i)
	return true
