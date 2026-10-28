class_name ShopCatalog
extends RefCounted

## Каталог магазина — все товары в одном месте. Новый товар — строка в ITEMS.
##   id       — ключ покупки в save.json (менять нельзя: пропадут покупки игроков)
##   type     — SKIN (скин героя), LOCATION (округ), BONUS_LEVEL (бонусный уровень)
##   name     — название на карточке
##   price    — цена в жетонах; 0 — есть у всех с самого начала
##   preview  — картинка для карточки и её кусок region (у скина — первый кадр idle)
##   unlocks  — что даёт покупка: у скина — папка кадров, у округа — его название
##              (как district в Levels.LIST), у бонусного уровня — путь сцены
##   soon     — ещё не готово: на карточке «скоро», купить нельзя
##   note     — пометка на карточке вместо обычной подсказки
## Округа (LOCATION) — локации для будущего редактора уровней: тайлы, фон и декор
## округа. Пока редактора нет, они только видны в магазине.
## Основные уровни не продаются: они открываются только прохождением (см. Levels).
##
## Цены (жетонов за забег по песочнице — до 6): первый скин — 15 (2–3 забега),
## дальше дороже — 25, 40, 60; округа и метро — на будущее, когда будут уровни.

const SKIN: String = "skin"
const LOCATION: String = "location"
const BONUS_LEVEL: String = "bonus_level"
## Скин по умолчанию: надет с самого начала и после сброса прогресса
const DEFAULT_SKIN: String = "student"
## Первый кадр idle — превью скина
const SKIN_PREVIEW: Rect2 = Rect2(0, 0, 32, 32)
## Пометка на карточках округов, пока нет редактора уровней
const EDITOR_NOTE: String = "Для редактора уровней — скоро"
## Одиночный блок земли из атласа тайлов — превью округа и уровня
const TILE_PREVIEW: Rect2 = Rect2(48, 48, 16, 16)
const TILES: String = "res://assets/sprites/tiles/tiles.png"

const ITEMS: Array[Dictionary] = [
	{"id": "student", "type": SKIN, "name": "Студент", "price": 0,
			"preview": "res://assets/sprites/characters/hero/student/idle.png", "region": SKIN_PREVIEW,
			"unlocks": "res://assets/sprites/characters/hero/student/"},
	{"id": "snegir", "type": SKIN, "name": "Снегирь", "price": 15,
			"preview": "res://assets/sprites/characters/hero/snegir/idle.png", "region": SKIN_PREVIEW,
			"unlocks": "res://assets/sprites/characters/hero/snegir/"},
	{"id": "partizan", "type": SKIN, "name": "Партизан", "price": 25,
			"preview": "res://assets/sprites/characters/hero/partizan/idle.png", "region": SKIN_PREVIEW,
			"unlocks": "res://assets/sprites/characters/hero/partizan/"},
	{"id": "morzh", "type": SKIN, "name": "Морж", "price": 40,
			"preview": "res://assets/sprites/characters/hero/morzh/idle.png", "region": SKIN_PREVIEW,
			"unlocks": "res://assets/sprites/characters/hero/morzh/"},
	{"id": "chetkiy", "type": SKIN, "name": "Чёткий", "price": 60,
			"preview": "res://assets/sprites/characters/hero/chetkiy/idle.png", "region": SKIN_PREVIEW,
			"unlocks": "res://assets/sprites/characters/hero/chetkiy/"},
	{"id": "central", "type": LOCATION, "name": "Центральный", "price": 0,
			"note": EDITOR_NOTE, "preview": TILES, "region": TILE_PREVIEW, "unlocks": "Центральный округ"},
	{"id": "soviet", "type": LOCATION, "name": "Советский", "price": 100, "soon": true,
			"note": EDITOR_NOTE, "preview": TILES, "region": TILE_PREVIEW, "unlocks": "Советский округ"},
	{"id": "kirov", "type": LOCATION, "name": "Кировский", "price": 150, "soon": true,
			"note": EDITOR_NOTE, "preview": TILES, "region": TILE_PREVIEW, "unlocks": "Кировский округ"},
	{"id": "metro", "type": BONUS_LEVEL, "name": "Омское метро", "price": 200, "soon": true,
			"preview": TILES, "region": TILE_PREVIEW, "unlocks": "res://levels/main/level_metro.tscn"},
]


## Товар по id. Нет такого — пустой словарь
static func find(id: String) -> Dictionary:
	for item: Dictionary in ITEMS:
		if item["id"] == id:
			return item
	return {}


## Товары одного вида (SKIN, LOCATION, BONUS_LEVEL) в порядке каталога
static func items_of(type: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in ITEMS:
		if item["type"] == type:
			result.append(item)
	return result


## Папка кадров скина. Не скин или нет такого — папка скина по умолчанию
static func skin_dir(id: String) -> String:
	var item: Dictionary = find(id)
	if item.get("type") != SKIN:
		item = find(DEFAULT_SKIN)
	return item["unlocks"]


## id бонусного уровня в каталоге по пути сцены. Не продаётся — пусто
static func level_item(level_path: String) -> String:
	for item: Dictionary in items_of(BONUS_LEVEL):
		if item["unlocks"] == level_path:
			return item["id"]
	return ""


## Превью товара для карточки: кусок картинки preview. Нет картинки — null
static func preview_texture(item: Dictionary) -> Texture2D:
	if not ResourceLoader.exists(item["preview"]):
		return null
	var texture: AtlasTexture = AtlasTexture.new()
	texture.atlas = load(item["preview"])
	texture.region = item["region"]
	return texture
