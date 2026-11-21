class_name Levels
extends RefCounted

## Список уровней игры — один на всё: из него строится экран выбора уровня,
## и по нему же финиш выбирает следующий уровень (следующий основной по порядку).
## Новый уровень — строка сюда. next_level у финиша заполнять не нужно: это только
## переопределение порядка (check_level предупредит, если оно расходится со списком).
##   path     — сцена уровня (по ней же хранится рекорд)
##   title    — название на карточке
##   district — округ Омска
##   district_id — необязательный ключ локации редактора
##   kind     — "main" (основной: открывается прохождением предыдущего основного)
##              или "bonus" (бонусный: открывается после основных)
##   wip      — необязательно: true — уровень в работе. В обычной сборке он как
##              несделанный («в разработке», не сыграть, финиш его пропускает),
##              в отладочной — играбелен с пометкой «в работе». Готов — убери флаг
## Сцены ещё нет на диске — карточка «в разработке».

const CHAPTER_ONE: String = "res://levels/story/chapter_01.tscn"
const CHAPTER_TWO: String = "res://levels/story/chapter_02.tscn"
const CHAPTER_THREE: String = "res://levels/story/chapter_03.tscn"
const CHAPTER_FOUR: String = "res://levels/story/chapter_04.tscn"
const CHAPTER_FIVE: String = "res://levels/story/chapter_05.tscn"
const CHAPTER_SIX: String = "res://levels/story/chapter_06.tscn"

const LIST: Array[Dictionary] = [
	{"path": CHAPTER_ONE, "title": "Преступление и наказание",
			"district": "Чкаловский посёлок", "kind": "story", "chapter": 1, "next": CHAPTER_TWO, "requires": ""},
	{"path": CHAPTER_TWO, "title": "Двойник",
			"district": "Автобус № 73", "kind": "story", "chapter": 2, "next": CHAPTER_THREE, "requires": CHAPTER_ONE},
	{"path": CHAPTER_THREE, "title": "Бедные люди",
			"district": "ОмГТУ · главный корпус", "kind": "story", "chapter": 3, "next": CHAPTER_FOUR, "requires": CHAPTER_TWO},
	{"path": CHAPTER_FOUR, "title": "Белые ночи",
			"district": "Любинский проспект · Тарские ворота", "kind": "story", "chapter": 4, "next": CHAPTER_FIVE, "requires": CHAPTER_THREE},
	{"path": CHAPTER_FIVE, "title": "Бесы",
			"district": "Омск-Пассажирский · Ленинградский мост · G-Drive Арена", "kind": "story", "chapter": 5, "next": CHAPTER_SIX, "requires": CHAPTER_FOUR},
	{"path": CHAPTER_SIX, "title": "Игрок",
			"district": "G-Drive Арена · Иртыш · Библиотека имени Пушкина", "kind": "story", "chapter": 6, "next": "res://levels/story/chapter_07.tscn", "requires": CHAPTER_FIVE},
	{"path": "res://levels/main/level_01_central.tscn", "title": "Центральный округ",
			"district": "От площади Бухгольца до Зелёного острова", "district_id": "central", "kind": "main"},
	{"path": "res://levels/main/level_03_kirov.tscn", "title": "Левый берег",
			"district": "Кировский округ", "district_id": "kirov", "kind": "main"},
	{"path": "res://levels/sandbox/level_sandbox.tscn", "title": "Песочница",
			"district": "Тренировочный двор", "kind": "training"},
	{"path": "res://levels/main/level_metro.tscn", "title": "Омское метро",
			"district": "Секретный уровень", "kind": "bonus"},
]

## Отладка: открыть все уровни до выхода из игры (клавиша U на выборе уровня,
## только в отладочной сборке).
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
	if index >= 0 and LIST[index].has("next"):
		return LIST[index]["next"]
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
	if index >= 0 and LIST[index].has("next"):
		var following: String = LIST[index]["next"]
		return following if ResourceLoader.exists(following) else ""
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


## Уровень пройден: герой дошёл до финиша
static func is_completed(index: int) -> bool:
	return Progress.is_level_completed(LIST[index]["path"])


## Первый доступный основной открыт всегда. Остальные ждут прохождения
## предыдущего доступного основного; бонус ждёт прохождения основных.
static func is_unlocked(index: int) -> bool:
	if debug_unlock_all or is_completed(index):
		return true
	if LIST[index].has("requires"):
		var prerequisite: String = LIST[index]["requires"]
		return prerequisite.is_empty() or Progress.is_level_completed(prerequisite)
	if LIST[index]["kind"] == "training":
		return true
	if LIST[index]["kind"] == "bonus":
		for i in LIST.size():
			if LIST[i]["kind"] == "main" and is_available(i) and not is_completed(i):
				return false
		return true
	for i in range(index - 1, -1, -1):
		if LIST[i]["kind"] == "main" and is_available(i):
			return is_completed(i)
	return true


## Округ редактора открывается после финиша в соответствующем основном уровне.
static func is_district_completed(district: String) -> bool:
	for i in LIST.size():
		if LIST[i].get("district_id") == district and is_completed(i):
			return true
	return false
