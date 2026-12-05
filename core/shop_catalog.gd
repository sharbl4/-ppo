class_name ShopCatalog
extends RefCounted

## Каталог скинов магазина и метаданные округов и бонусных уровней.
##   id       — ключ покупки в save.json (менять нельзя: пропадут покупки игроков)
##   type     — SKIN (скин героя), LOCATION (округ), BONUS_LEVEL (бонусный уровень)
##   name     — название на карточке
##   price    — цена в жетонах; 0 — есть у всех с самого начала
##   preview  — картинка для карточки и её кусок region (у скина — первый кадр idle)
##   unlocks  — что даёт покупка: у скина — папка кадров, у округа — его название
##              (как district в Levels.LIST), у бонусного уровня — путь сцены
##   soon     — ещё не готово: на карточке «скоро», купить нельзя
##   note     — пометка на карточке вместо обычной подсказки
## Цены округов и бонусных уровней оставлены для чтения старых сохранений.
## Магазин продаёт только скины; доступ к уровням и округам зависит от прохождения.
##
## Цены (жетонов за забег по песочнице — до 6): первый скин — 15 (2–3 забега),
## дальше дороже — 25, 40, 60.

const SKIN: String = "skin"
const LOCATION: String = "location"
const BONUS_LEVEL: String = "bonus_level"
## Скин по умолчанию: надет с самого начала и после сброса прогресса
const DEFAULT_SKIN: String = "student"
## Первый кадр idle — превью скина
const SKIN_PREVIEW: Rect2 = Rect2(0, 0, 32, 32)
const COLLAB_PREVIEW: Rect2 = Rect2(0, 0, 113, 68)
## Пометка на карточках округов
const EDITOR_NOTE: String = "Локация редактора уровней"
## Одиночный блок земли из атласа тайлов — превью округа и уровня
const TILE_PREVIEW: Rect2 = Rect2(48, 48, 16, 16)
const TILES: String = "res://assets/sprites/tiles/tiles.png"

const ITEMS: Array[Dictionary] = [
	{"id": "student", "type": SKIN, "name": "Студент", "price": 0,
			"preview": "res://assets/sprites/characters/hero/student/idle.png", "region": SKIN_PREVIEW,
			"unlocks": "res://assets/sprites/characters/hero/student/"},
	{"id": "jvcr_black", "type": SKIN, "name": "JVCR Black", "price": 15,
			"preview": "res://assets/sprites/characters/hero/jvcr_black/preview.png", "region": COLLAB_PREVIEW,
			"unlocks": "res://assets/sprites/characters/hero/jvcr_black/", "directional": true},
	{"id": "jvcr_ice", "type": SKIN, "name": "JVCR Ice", "price": 25,
			"preview": "res://assets/sprites/characters/hero/jvcr_ice/preview.png", "region": COLLAB_PREVIEW,
			"unlocks": "res://assets/sprites/characters/hero/jvcr_ice/", "directional": true},
	{"id": "jvcr_violet", "type": SKIN, "name": "JVCR Violet", "price": 25,
			"preview": "res://assets/sprites/characters/hero/jvcr_violet/preview.png", "region": COLLAB_PREVIEW,
			"unlocks": "res://assets/sprites/characters/hero/jvcr_violet/", "directional": true},
	{"id": "ppo_jvcr_black", "type": SKIN, "name": "#ППОxJVCR Black", "price": 40,
			"preview": "res://assets/sprites/characters/hero/ppo_jvcr_black/preview.png", "region": COLLAB_PREVIEW,
			"unlocks": "res://assets/sprites/characters/hero/ppo_jvcr_black/", "directional": true},
	{"id": "ppo_jvcr_garage", "type": SKIN, "name": "#ППОxJVCR Garage", "price": 60,
			"preview": "res://assets/sprites/characters/hero/ppo_jvcr_garage/preview.png", "region": COLLAB_PREVIEW,
			"unlocks": "res://assets/sprites/characters/hero/ppo_jvcr_garage/", "directional": true},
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
	{"id": "soviet", "type": LOCATION, "name": "Советский", "price": 100,
			"note": EDITOR_NOTE, "preview": TILES, "region": TILE_PREVIEW, "unlocks": "Советский округ"},
	{"id": "kirov", "type": LOCATION, "name": "Кировский", "price": 150,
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
