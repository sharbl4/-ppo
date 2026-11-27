class_name Levels
extends RefCounted

## Сюжетные главы в порядке прохождения. По пути сцены хранятся рекорды.
## Старые самостоятельные уровни учитываются отдельно для истории прогресса.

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
			"district": "G-Drive Арена · Иртыш · Библиотека имени Пушкина", "kind": "story", "chapter": 6, "next": "", "requires": CHAPTER_FIVE},
]

# Keep historic paths for records and migration. The scenes can still serve
# editor and regression fixtures.
const RETIRED: Array[String] = [
	"res://levels/main/level_01_central.tscn",
	"res://levels/main/level_03_kirov.tscn",
	"res://levels/sandbox/level_sandbox.tscn",
	"res://levels/main/level_metro.tscn",
]
const RETIRED_TITLES := ["Центральный округ", "Левый берег", "Песочница", "Омское метро"]
const LEGACY_DISTRICT_LEVELS := {"central": RETIRED[0], "kirov": RETIRED[1]}


static func is_retired(path: String) -> bool:
	if path in RETIRED:
		return true
	if path.get_base_dir() != "res://levels":
		return false
	for old_path: String in RETIRED:
		if old_path.get_file() == path.get_file():
			return true
	return false

static func archived_title(path: String) -> String:
	var index := RETIRED.find(path)
	return RETIRED_TITLES[index] if index >= 0 else ""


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


## Следующая глава сюжета, если она есть.
static func next_in_list(path: String) -> String:
	var index := find(path)
	return LIST[index]["next"] if index >= 0 else ""


## Следующая доступная сцена главы.
static func next_main(path: String) -> String:
	var following := next_in_list(path)
	return following if not following.is_empty() and ResourceLoader.exists(following) else ""


static func first_main() -> String:
	return CHAPTER_ONE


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


## Главу открывает прохождение предыдущей.
static func is_unlocked(index: int) -> bool:
	if debug_unlock_all or is_completed(index):
		return true
	var prerequisite: String = LIST[index]["requires"]
	return prerequisite.is_empty() or Progress.is_level_completed(prerequisite)


## Округ редактора открывается после финиша в соответствующем основном уровне.
static func is_district_completed(district: String) -> bool:
	var legacy: String = LEGACY_DISTRICT_LEVELS.get(district, "")
	return (not legacy.is_empty() and Progress.is_level_completed(legacy)) \
		or (district == "kirov" and Progress.is_level_completed(CHAPTER_FIVE))
