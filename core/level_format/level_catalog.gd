class_name LevelCatalog
extends RefCounted

## Каталог объектов уровня — единственный источник для редактора уровней, сборки
## (LevelBuilder), перевода сцены в JSON (LevelSerializer) и проверки (LevelValidator).
## Новый объект для редактора — строка в TYPES (тест tests/test_level_catalog.gd
## сверит её со сценой).
##
## Поля типа:
##   title    — название в палитре и в сообщениях
##   category — раздел палитры (Category)
##   scene    — сцена объекта
##   icon     — значок палитры (assets/ui/icons/<icon>.svg)
##   size     — сколько клеток занимает [ширина, высота] (выделение в редакторе)
##   anchor   — где точка объекта относительно левого нижнего угла его клетки, px
##   folder   — папка уровня (Enemies, Pickups…); пусто — корень уровня
##   group    — группа для лимитов (GROUPS)
##   limit    — необязательно: не больше стольких на уровень
##   palette  — необязательно: false — только для наших уровней, в палитре нет
##   props    — свойства, которые можно менять (см. ниже)
##
## Поля свойства:
##   title    — подпись в редакторе
##   kind     — int, float, bool, enum, text, vector (пиксели [x, y]),
##              tile_size (размер в клетках [w, h], в сцене — Vector2 в пикселях)
##   default  — значение по умолчанию (как в JSON)
##   min, max — пределы (у vector и tile_size — по каждой оси)
##   step     — шаг дробного числа: в JSON значение округляется до него
##   values   — у enum: имя в JSON → значение в сцене
##   max_length — у text: длина не больше
##   apply    — необязательно: false — свойства у сцены пока нет, хранится в meta узла
##   hidden   — необязательно: true — только для наших уровней, в редакторе не видно

## Разделы палитры
enum Category { START, BONUS, ENEMY, TRANSPORT, HAZARD, DECOR, HINT }

## Сторона клетки, px
const TILE: int = 16
## Уровень не больше стольких клеток
const MAX_SIZE: Vector2i = Vector2i(1024, 64)
## Объектов и подсказок на уровне вместе не больше
const MAX_OBJECTS: int = 400
## Дробные числа в JSON — не больше стольких знаков после запятой
const FLOAT_DECIMALS: int = 6
## Дробное число без дробной части меньше этого пишется как целое
const MAX_EXACT_INT: float = 1e15
## Точность, с которой шаг свойства считается целым числом сотых, тысячных…
const STEP_PRECISION: float = 0.000001

const CATEGORY_TITLES: Dictionary = {
	Category.START: "Старт и финиш",
	Category.BONUS: "Жетоны и бонусы",
	Category.ENEMY: "Враги и люди",
	Category.TRANSPORT: "Транспорт",
	Category.HAZARD: "Опасности",
	Category.DECOR: "Декор",
	Category.HINT: "Подсказки",
}

## Тип подсказки: в JSON подсказки лежат отдельным разделом hints
const HINT_TYPE: String = "hint_zone"
## Старт — это герой шаблона уровня, его не создают, а переносят
const START_TYPE: String = "start"

## Группы для лимитов: min/max на уровень (min 1 и max 1 — ровно один),
## missing — что сказать, если меньше min
const GROUPS: Dictionary = {
	"start": {"title": "старт", "min": 1, "max": 1, "missing": "нет старта (героя)"},
	"finish": {"title": "финиш", "min": 1, "max": 1, "missing": "нет финиша"},
	"pickups": {"title": "жетоны и бонусы", "max": 200},
	"enemies": {"title": "враги и люди", "max": 60},
	"transport": {"title": "транспорт", "max": 16},
	"hazards": {"title": "опасности", "max": 40},
	"decor": {"title": "декор", "max": 120},
	"hints": {"title": "подсказки", "max": 30},
}

const _TRANSPORT_PROPS: Dictionary = {
	"offset": {"title": "Путь, px", "kind": "vector", "default": [96, 0],
			"min": [-1024, -256], "max": [1024, 256]},
	"speed_ratio": {"title": "Скорость (доля героя)", "kind": "float", "default": 0.6,
			"min": 0.1, "max": 0.64, "step": 0.01},
	"pause_time": {"title": "Стоянка, с", "kind": "float", "default": 0.15,
			"min": 0.0, "max": 2.0, "step": 0.05},
}
const _NEXT_LEVEL_PROP: Dictionary = {
	"next_level": {"title": "Следующий уровень", "kind": "text", "default": "",
			"max_length": 200, "hidden": true},
	"continue_directly": {"title": "Переход сразу", "kind": "bool", "default": false, "hidden": true},
}

## Все объекты уровня в порядке палитры
const TYPES: Dictionary = {
	"start": {"title": "Старт", "category": Category.START,
			"scene": "res://characters/player/player.tscn", "icon": "play",
			"size": [1, 2], "anchor": [8, -12], "folder": "", "group": "start", "props": {}},
	"finish_flag": {"title": "Флаг финиша", "category": Category.START,
			"scene": "res://objects/finish/finish.tscn", "icon": "trophy",
			"size": [1, 3], "anchor": [8, -24], "folder": "", "group": "finish",
			"props": _NEXT_LEVEL_PROP},
	"finish_gates": {"title": "Тарские ворота", "category": Category.START,
			"scene": "res://objects/finish/finish_gates.tscn", "icon": "door-open",
			"size": [4, 4], "anchor": [8, -24], "folder": "", "group": "finish",
			"props": _NEXT_LEVEL_PROP},
	"token": {"title": "Жетон", "category": Category.BONUS,
			"scene": "res://objects/pickups/token.tscn", "icon": "coins",
			"size": [1, 1], "anchor": [8, -8], "folder": "Pickups", "group": "pickups",
			"props": {
				"tier": {"title": "Номинал", "kind": "enum", "default": "silver",
						"values": {"silver": 0, "gold": 1, "diamond": 2}, "apply": false},
			}},
	"coffee_cup": {"title": "Кофе", "category": Category.BONUS,
			"scene": "res://objects/pickups/coffee_cup.tscn", "icon": "coffee",
			"size": [1, 2], "anchor": [8, -10], "folder": "Pickups", "group": "pickups",
			"props": {}},
	"omsk_bird": {"title": "Омская птица", "category": Category.BONUS,
			"scene": "res://objects/pickups/omsk_bird.tscn", "icon": "bird",
			"size": [2, 2], "anchor": [8, -10], "folder": "Pickups", "group": "pickups",
			"props": {}},
	"coffee_shop": {"title": "Кофейня", "category": Category.BONUS,
			"scene": "res://objects/checkpoints/coffee_shop.tscn", "icon": "house",
			"size": [3, 2], "anchor": [8, 0], "folder": "Pickups", "group": "pickups",
			"limit": 10, "props": {}},
	"pigeon": {"title": "Голубь", "category": Category.ENEMY,
			"scene": "res://characters/enemies/pigeon/pigeon.tscn", "icon": "bird",
			"size": [2, 1], "anchor": [8, -9], "folder": "Enemies", "group": "enemies",
			"props": {
				"patrol_distance": {"title": "Ходит в стороны, px", "kind": "float",
						"default": 48.0, "min": 0.0, "max": 160.0, "step": 1.0},
			}},
	"crow": {"title": "Ворона", "category": Category.ENEMY,
			"scene": "res://characters/enemies/crow/crow.tscn", "icon": "bird",
			"size": [2, 1], "anchor": [8, -8], "folder": "Enemies", "group": "enemies",
			"props": {
				"patrol_distance": {"title": "Летает в стороны, px", "kind": "float",
						"default": 70.0, "min": 0.0, "max": 240.0, "step": 1.0},
				"wave_amplitude": {"title": "Волна, px", "kind": "float",
						"default": 14.0, "min": 0.0, "max": 32.0, "step": 1.0},
			}},
	"magpie": {"title": "Сорока", "category": Category.ENEMY,
			"scene": "res://characters/enemies/magpie/magpie.tscn", "icon": "bird",
			"size": [2, 1], "anchor": [8, -8], "folder": "Enemies", "group": "enemies",
			"props": {
				"detect_radius": {"title": "Замечает героя, px", "kind": "float",
						"default": 90.0, "min": 32.0, "max": 192.0, "step": 1.0},
			}},
	"scooter": {"title": "Самокат", "category": Category.ENEMY,
			"scene": "res://characters/enemies/scooter/scooter.tscn", "icon": "timer",
			"size": [2, 2], "anchor": [8, -10], "folder": "Enemies", "group": "enemies",
			"props": {
				"start_direction": {"title": "Едет сначала", "kind": "enum",
						"default": "left", "values": {"left": -1, "right": 1}},
			}},
	"tourist": {"title": "Турист", "category": Category.ENEMY,
			"scene": "res://characters/enemies/tourist/tourist.tscn", "icon": "users",
			"size": [1, 2], "anchor": [8, -14], "folder": "Enemies", "group": "enemies",
			"props": {
				"patrol_distance": {"title": "Ходит в стороны, px", "kind": "float",
						"default": 32.0, "min": 0.0, "max": 64.0, "step": 1.0},
			}},
	"gazelle": {"title": "ГАЗель", "category": Category.TRANSPORT,
			"scene": "res://objects/platforms/gazelle.tscn", "icon": "map",
			"size": [5, 2], "anchor": [8, 0], "folder": "Platforms", "group": "transport",
			"props": _TRANSPORT_PROPS},
	"paz": {"title": "ПАЗ", "category": Category.TRANSPORT,
			"scene": "res://objects/platforms/paz.tscn", "icon": "map",
			"size": [6, 2], "anchor": [8, 0], "folder": "Platforms", "group": "transport",
			"props": _TRANSPORT_PROPS},
	"trolleybus": {"title": "Троллейбус", "category": Category.TRANSPORT,
			"scene": "res://objects/platforms/trolleybus.tscn", "icon": "map",
			"size": [11, 2], "anchor": [8, 0], "folder": "Platforms", "group": "transport",
			"props": _TRANSPORT_PROPS},
	"ikarus": {"title": "Икарус", "category": Category.TRANSPORT,
			"scene": "res://objects/platforms/ikarus.tscn", "icon": "map",
			"size": [15, 2], "anchor": [8, 0], "folder": "Platforms", "group": "transport",
			"props": _TRANSPORT_PROPS},
	"manhole": {"title": "Люк со Степанычем", "category": Category.HAZARD,
			"scene": "res://objects/hazards/manhole.tscn", "icon": "lock",
			"size": [4, 1], "anchor": [0, 0], "folder": "Hazards", "group": "hazards",
			"props": {
				"width_tiles": {"title": "Ширина дыры, клеток", "kind": "int",
						"default": 4, "min": 3, "max": 4},
				"phase_offset": {"title": "Сдвиг цикла, с", "kind": "float",
						"default": 0.0, "min": 0.0, "max": 5.0, "step": 0.1},
			}},
	"pit": {"title": "Яма", "category": Category.HAZARD,
			"scene": "res://objects/hazards/pit.tscn", "icon": "x",
			"size": [4, 2], "anchor": [0, 0], "folder": "Hazards", "group": "hazards",
			"palette": false,
			"props": {
				"size": {"title": "Размер, px", "kind": "vector", "default": [64, 32],
						"min": [16, 16], "max": [512, 256]},
			}},
	"lyubochka_bench": {"title": "Любочка на скамейке", "category": Category.DECOR,
			"scene": "res://objects/decor/lyubochka_bench.tscn", "icon": "sparkles",
			"size": [3, 2], "anchor": [8, 0], "folder": "Decor", "group": "decor", "props": {}},
	"street_lamp": {"title": "Фонарь", "category": Category.DECOR,
			"scene": "res://objects/decor/street_lamp.tscn", "icon": "lightbulb",
			"size": [1, 4], "anchor": [8, 0], "folder": "Decor", "group": "decor", "props": {}},
	"bench": {"title": "Лавка", "category": Category.DECOR,
			"scene": "res://objects/decor/bench.tscn", "icon": "sparkles",
			"size": [2, 1], "anchor": [8, 0], "folder": "Decor", "group": "decor", "props": {}},
	"trash_bin": {"title": "Урна", "category": Category.DECOR,
			"scene": "res://objects/decor/trash_bin.tscn", "icon": "trash-2",
			"size": [1, 1], "anchor": [8, 0], "folder": "Decor", "group": "decor", "props": {}},
	"hint_zone": {"title": "Подсказка", "category": Category.HINT,
			"scene": "res://objects/hints/hint_zone.tscn", "icon": "info",
			"size": [8, 6], "anchor": [0, 0], "folder": "Hints", "group": "hints",
			"props": {
				"preset": {"title": "Подсказка", "kind": "enum", "default": "jump",
						"values": {
							"run": HintZone.Preset.RUN, "jump": HintZone.Preset.JUMP,
							"short_jump": HintZone.Preset.SHORT_JUMP,
							"long_jump": HintZone.Preset.LONG_JUMP,
							"stomp": HintZone.Preset.STOMP, "token": HintZone.Preset.TOKEN,
							"coffee": HintZone.Preset.COFFEE, "glide": HintZone.Preset.GLIDE,
							"checkpoint": HintZone.Preset.CHECKPOINT,
							"manhole": HintZone.Preset.MANHOLE, "ride": HintZone.Preset.RIDE,
							"custom": HintZone.Preset.CUSTOM,
						}},
				"text": {"title": "Свой текст", "kind": "text", "default": "", "max_length": 120},
				"icon": {"title": "Значок", "kind": "enum", "default": "auto",
						"values": {
							"auto": HintZone.Icon.AUTO, "none": HintZone.Icon.NONE,
							"move": HintZone.Icon.MOVE, "jump": HintZone.Icon.JUMP,
							"jump_hold": HintZone.Icon.JUMP_HOLD,
						}},
				"action": {"title": "Своё действие", "kind": "text", "default": "",
						"max_length": 40, "hidden": true},
				"size": {"title": "Размер, клеток", "kind": "tile_size", "default": [8, 6],
						"min": [1, 1], "max": [40, 20]},
			}},
}


## Такой тип есть в каталоге
static func has_type(type: String) -> bool:
	return TYPES.has(type)


## Описание типа (пусто — такого типа нет)
static func get_entry(type: String) -> Dictionary:
	return TYPES.get(type, {})


## Тип объекта по пути его сцены (пусто — сцены нет в каталоге)
static func type_for_scene(scene_path: String) -> String:
	for type: String in TYPES:
		if TYPES[type]["scene"] == scene_path:
			return type
	return ""


## Типы раздела палитры по порядку (без тех, что только для наших уровней)
static func palette_types(category: Category) -> PackedStringArray:
	var result: PackedStringArray = []
	for type: String in TYPES:
		var entry: Dictionary = TYPES[type]
		if entry["category"] == category and entry.get("palette", true):
			result.append(type)
	return result


## Точка объекта на уровне, px: левый нижний угол клетки at + anchor типа + сдвиг off
static func world_position(type: String, at: Vector2i, off: Vector2i = Vector2i.ZERO) -> Vector2:
	var anchor: Array = get_entry(type).get("anchor", [0, 0])
	return Vector2(at.x * TILE + anchor[0] + off.x, (at.y + 1) * TILE + anchor[1] + off.y)


## Клетка и сдвиг (0..15 px по каждой оси) для точки объекта pos (целые пиксели).
## Ответ: {"at": Vector2i, "off": Vector2i}
static func place(type: String, pos: Vector2i) -> Dictionary:
	var anchor: Array = get_entry(type).get("anchor", [0, 0])
	var local: Vector2i = pos - Vector2i(anchor[0], anchor[1])
	var at: Vector2i = Vector2i(floori(local.x / float(TILE)), floori(local.y / float(TILE)) - 1)
	var off: Vector2i = local - Vector2i(at.x * TILE, (at.y + 1) * TILE)
	return {"at": at, "off": off}


## Описание свойства name у типа (пусто — такого свойства нет)
static func prop_spec(type: String, name: String) -> Dictionary:
	return get_entry(type).get("props", {}).get(name, {})


## Значение свойства объекта для сцены (из props объекта или по умолчанию).
## object — объект уровня из LevelData
static func scene_value(object: Dictionary, name: String) -> Variant:
	var spec: Dictionary = prop_spec(object["type"], name)
	return to_scene(spec, object["props"].get(name, spec.get("default")))


## Значение свойства как в JSON (по умолчанию, если в props его нет)
static func json_value(object: Dictionary, name: String) -> Variant:
	var spec: Dictionary = prop_spec(object["type"], name)
	return object["props"].get(name, spec.get("default"))


## Значение из JSON подходит свойству по виду (пределы — отдельно, in_range).
## Пусто — подходит, иначе — что не так
static func type_error(spec: Dictionary, value: Variant) -> String:
	match spec["kind"]:
		"int":
			if not _is_number(value) or float(value) != floorf(float(value)):
				return "нужно целое число"
		"float":
			if not _is_number(value):
				return "нужно число"
		"bool":
			if not value is bool:
				return "нужно да или нет"
		"enum":
			if not value is String or not spec["values"].has(value):
				return "нужно одно из: " + ", ".join(PackedStringArray(spec["values"].keys()))
		"text":
			if not value is String:
				return "нужен текст"
		"vector", "tile_size":
			if not value is Array or value.size() != 2 or not _is_number(value[0]) \
					or not _is_number(value[1]) or float(value[0]) != floorf(float(value[0])) \
					or float(value[1]) != floorf(float(value[1])):
				return "нужна пара целых чисел [x, y]"
	return ""


## Значение в пределах свойства (min, max, max_length). Вид уже проверен type_error
static func in_range(spec: Dictionary, value: Variant) -> bool:
	match spec["kind"]:
		"int", "float":
			return float(value) >= float(spec["min"]) - 0.000001 \
					and float(value) <= float(spec["max"]) + 0.000001
		"text":
			return value.length() <= int(spec["max_length"])
		"vector", "tile_size":
			for axis: int in 2:
				if float(value[axis]) < float(spec["min"][axis]) \
						or float(value[axis]) > float(spec["max"][axis]):
					return false
	return true


## Значение из JSON → значение для сцены (int, float, Vector2…)
static func to_scene(spec: Dictionary, value: Variant) -> Variant:
	match spec["kind"]:
		"int":
			return int(value)
		"float":
			return float(value)
		"enum":
			return spec["values"][value]
		"vector":
			return Vector2(float(value[0]), float(value[1]))
		"tile_size":
			return Vector2(float(value[0]) * TILE, float(value[1]) * TILE)
	return value


## Значение из сцены → каноническое значение для JSON. Не переводится точно
## (размер не кратен клетке, такого варианта нет) — null
static func from_scene(spec: Dictionary, value: Variant) -> Variant:
	match spec["kind"]:
		"int":
			return int(value)
		"float":
			return snapped_float(float(value), float(spec.get("step", 0.0)))
		"bool", "text":
			return value if spec["kind"] == "bool" else str(value)
		"enum":
			for name: String in spec["values"]:
				if spec["values"][name] == value:
					return name
			return null
		"vector":
			var vector: Vector2 = value
			if vector != vector.round():
				return null
			return [int(vector.x), int(vector.y)]
		"tile_size":
			var size: Vector2 = value / TILE
			if size != size.round():
				return null
			return [int(size.x), int(size.y)]
	return value


## Дробное число, округлённое до шага step (0 — без округления). Целое — int.
## После шага — ещё и до его числа знаков: snappedf(0.15, 0.05) даёт 0.15000000000000002,
## а нужно ровно 0.15 — иначе JSON и хэш разойдутся с записанным вручную значением
static func snapped_float(value: float, step: float) -> Variant:
	var result: float = value
	if step > 0.0:
		var scale: float = pow(10.0, _decimals(step))
		result = roundf(snappedf(value, step) * scale) / scale
	if result == floorf(result) and absf(result) < MAX_EXACT_INT:
		return int(result)
	return result


## Сколько знаков после запятой у шага (0.05 → 2), не больше FLOAT_DECIMALS
static func _decimals(step: float) -> int:
	for digits: int in FLOAT_DECIMALS:
		var scaled: float = step * pow(10.0, digits)
		# Не is_equal_approx: у малых чисел он считает 0.00001 равным нулю
		if scaled >= 1.0 - STEP_PRECISION and absf(scaled - roundf(scaled)) < STEP_PRECISION:
			return digits
	return FLOAT_DECIMALS


## Значение в JSON — число (JSON читает все числа как float)
static func _is_number(value: Variant) -> bool:
	return value is float or value is int
