class_name LevelData
extends RefCounted

## Уровень в памяти — то, что лежит в JSON: сведения (meta), тайлы и объекты.
## Его правит редактор, собирает LevelBuilder, проверяет LevelValidator.
##
## Файл:
##   {"format": "omsk_level", "version": 1,
##    "meta": {"id", "title", "author", "district", "created", "modified", "verified", "hash"},
##    "terrain": {"origin": [x, y], "size": [w, h], "rows": ["40.6#", …]},
##    "objects": [{"type": "token", "at": [x, y], "off": [dx, dy], "props": {…}}, …],
##    "hints": [{"at": [x, y], "props": {"preset": "jump", …}}, …]}
##   origin — клетка левого верхнего угла тайлов; rows — строки сверху вниз (LevelTiles);
##   at — клетка объекта, off — сдвиг в пикселях 0..15 (только у перенесённых из сцены),
##   props — только свойства не по умолчанию (LevelCatalog).
##
## Текст JSON канонический (to_json): ключи в постоянном порядке, объекты отсортированы,
## дробные числа — с постоянным числом знаков. Одинаковый уровень — один и тот же текст
## и один хэш на ПК и телефоне. Хэш (content_hash) — от тайлов, объектов и подсказок,
## без meta: «пройден автором» (verified) верен, только пока хэш совпадает.
## Версии — как в SaveStore: нет version — версия 1; старые файлы доводятся до
## CURRENT_VERSION цепочкой _migrate_vN. Меняешь формат — подними CURRENT_VERSION,
## добавь _migrate_vN и проверку в tests/test_level_format.gd.

const FORMAT: String = "omsk_level"
const CURRENT_VERSION: int = 1
## Отступ в записанном JSON
const JSON_INDENT: String = "\t"

var id: String = ""
var title: String = ""
var author: String = ""
## Округ — id локации из ShopCatalog (central, soviet…)
var district: String = ""
## Даты — «2026-10-28T18:00:00»
var created: String = ""
var modified: String = ""
## Пройден автором (верно, только пока не менялось содержимое)
var verified: bool = false
## Клетка левого верхнего угла тайлов и их размер в клетках
var origin: Vector2i = Vector2i.ZERO
var size: Vector2i = Vector2i.ZERO
## Виды клеток (LevelTiles.Kind) построчно сверху, size.x × size.y
var tiles: PackedByteArray = PackedByteArray()
## Объекты: {"type": String, "at": Vector2i, "off": Vector2i, "props": Dictionary}
var objects: Array[Dictionary] = []
## Подсказки — такие же объекты с type = LevelCatalog.HINT_TYPE
var hints: Array[Dictionary] = []


## Прочитать уровень из текста JSON. Не уровень, слишком новая версия или испорченные
## тайлы — null (и ошибка в issues); испорченный объект пропускается с ошибкой
static func parse(text: String, issues: Array[LevelIssue]) -> LevelData:
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		issues.append(LevelIssue.error(&"bad_json", "Файл уровня испорчен: это не JSON"))
		return null
	return from_dict(json.data, issues)


## Уровень из словаря JSON (см. parse)
static func from_dict(raw: Dictionary, issues: Array[LevelIssue]) -> LevelData:
	if raw.get("format") != FORMAT:
		issues.append(LevelIssue.error(&"not_level", "Это не уровень «Попытайся покинуть Омск»"))
		return null
	var version: Variant = raw.get("version", 1.0)
	var from: int = int(version) if (version is float or version is int) and version >= 1 else 1
	if from > CURRENT_VERSION:
		issues.append(LevelIssue.error(&"too_new",
				"Уровень из более новой версии игры (формат %d, а игра знает до %d) — обнови игру"
				% [from, CURRENT_VERSION]))
		return null
	raw = _migrate(raw, from)
	var data: LevelData = LevelData.new()
	data._read_meta(_dictionary(raw.get("meta")))
	if not data._read_terrain(_dictionary(raw.get("terrain")), issues):
		return null
	for item: Variant in _array(raw.get("objects")):
		data._read_object(item, false, issues)
	for item: Variant in _array(raw.get("hints")):
		data._read_object(item, true, issues)
	data.sort_objects()
	var meta: Dictionary = _dictionary(raw.get("meta"))
	if data.verified and meta.get("hash") != data.content_hash():
		data.verified = false
		issues.append(LevelIssue.warning(&"hash_mismatch",
				"Уровень изменён после прохождения автором — отметка «пройден» снята"))
	return data


## Вид клетки (LevelTiles.Kind); за пределами тайлов — воздух
func get_tile(cell: Vector2i) -> int:
	var local: Vector2i = cell - origin
	if local.x < 0 or local.y < 0 or local.x >= size.x or local.y >= size.y:
		return LevelTiles.Kind.AIR
	return tiles[local.y * size.x + local.x]


## Все непустые клетки: клетка → вид (LevelTiles.Kind)
func used_cells() -> Dictionary:
	var cells: Dictionary = {}
	for y: int in size.y:
		for x: int in size.x:
			var kind: int = tiles[y * size.x + x]
			if kind != LevelTiles.Kind.AIR:
				cells[origin + Vector2i(x, y)] = kind
	return cells


## Заменить все тайлы: cells — клетка → вид. Размер — по крайним непустым клеткам
func set_cells(cells: Dictionary) -> void:
	if cells.is_empty():
		origin = Vector2i.ZERO
		size = Vector2i.ZERO
		tiles = PackedByteArray()
		return
	var first: Vector2i = cells.keys()[0]
	var top_left: Vector2i = first
	var bottom_right: Vector2i = first
	for cell: Vector2i in cells:
		top_left = Vector2i(mini(top_left.x, cell.x), mini(top_left.y, cell.y))
		bottom_right = Vector2i(maxi(bottom_right.x, cell.x), maxi(bottom_right.y, cell.y))
	origin = top_left
	size = bottom_right - top_left + Vector2i.ONE
	tiles = PackedByteArray()
	tiles.resize(size.x * size.y)
	for cell: Vector2i in cells:
		var local: Vector2i = cell - origin
		tiles[local.y * size.x + local.x] = cells[cell]


## Добавить объект (подсказка уходит в hints). props — значения как в JSON
func add_object(type: String, at: Vector2i, off: Vector2i = Vector2i.ZERO,
		props: Dictionary = {}) -> Dictionary:
	var item: Dictionary = {"type": type, "at": at, "off": off, "props": props}
	if type == LevelCatalog.HINT_TYPE:
		hints.append(item)
	else:
		objects.append(item)
	return item


## Объекты и подсказки вместе
func all_objects() -> Array[Dictionary]:
	var result: Array[Dictionary] = objects.duplicate()
	result.append_array(hints)
	return result


## Объекты типа type
func objects_of(type: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in all_objects():
		if item["type"] == type:
			result.append(item)
	return result


## Постоянный порядок: слева направо, сверху вниз, потом по типу и свойствам
func sort_objects() -> void:
	objects.sort_custom(_object_less)
	hints.sort_custom(_object_less)


## Хэш содержимого (тайлы, объекты, подсказки — без meta), sha256 канонического текста
func content_hash() -> String:
	var content: Dictionary = _content()
	return LevelJson.write_inline(content).sha256_text()


## Канонический словарь JSON (ключи в постоянном порядке)
func to_dict() -> Dictionary:
	sort_objects()
	var result: Dictionary = {"format": FORMAT, "version": CURRENT_VERSION}
	result["meta"] = {"id": id, "title": title, "author": author, "district": district,
			"created": created, "modified": modified, "verified": verified,
			"hash": content_hash()}
	result.merge(_content())
	return result


## Канонический текст JSON — его пишет LevelStorage
func to_json() -> String:
	return LevelJson.write(to_dict(), JSON_INDENT)


## Копия уровня (для отмены в редакторе и тестов)
func duplicate_level() -> LevelData:
	var issues: Array[LevelIssue] = []
	return from_dict(JSON.parse_string(to_json()), issues)


## Тайлы, объекты и подсказки — то, от чего считается хэш
func _content() -> Dictionary:
	sort_objects()
	var rows: Array = []
	for y: int in size.y:
		rows.append(LevelTiles.encode_row(tiles.slice(y * size.x, (y + 1) * size.x)))
	var terrain: Dictionary = {"origin": [origin.x, origin.y], "size": [size.x, size.y], "rows": rows}
	var object_list: Array = []
	for item: Dictionary in objects:
		object_list.append(_object_to_dict(item, true))
	var hint_list: Array = []
	for item: Dictionary in hints:
		hint_list.append(_object_to_dict(item, false))
	return {"terrain": terrain, "objects": object_list, "hints": hint_list}


## Объект в JSON: тип (у подсказок его нет), клетка, сдвиг (если есть), свойства не по
## умолчанию по алфавиту
static func _object_to_dict(item: Dictionary, with_type: bool) -> Dictionary:
	var result: Dictionary = {}
	if with_type:
		result["type"] = item["type"]
	var at: Vector2i = item["at"]
	var off: Vector2i = item["off"]
	result["at"] = [at.x, at.y]
	if off != Vector2i.ZERO:
		result["off"] = [off.x, off.y]
	var props: Dictionary = item["props"]
	if not props.is_empty():
		var names: Array = props.keys()
		names.sort()
		var sorted_props: Dictionary = {}
		for name: String in names:
			sorted_props[name] = props[name]
		result["props"] = sorted_props
	return result


func _read_meta(meta: Dictionary) -> void:
	id = _string(meta.get("id"))
	title = _string(meta.get("title"))
	author = _string(meta.get("author"))
	district = _string(meta.get("district"))
	created = _string(meta.get("created"))
	modified = _string(meta.get("modified"))
	verified = meta.get("verified") == true


## Тайлы из JSON. false — испорчены (уровень не прочитать)
func _read_terrain(terrain: Dictionary, issues: Array[LevelIssue]) -> bool:
	var top_left: Variant = _cell(terrain.get("origin", [0, 0]))
	var dimensions: Variant = _cell(terrain.get("size", [0, 0]))
	var rows: Array = _array(terrain.get("rows"))
	if top_left == null or dimensions == null or dimensions.x < 0 or dimensions.y < 0 \
			or dimensions.x > LevelCatalog.MAX_SIZE.x or dimensions.y > LevelCatalog.MAX_SIZE.y \
			or rows.size() != dimensions.y:
		issues.append(LevelIssue.error(&"bad_terrain", "Тайлы уровня испорчены: размер не совпадает"))
		return false
	origin = top_left
	size = dimensions
	tiles = PackedByteArray()
	for y: int in size.y:
		var row: PackedByteArray = LevelTiles.decode_row(_string(rows[y]), size.x)
		if row.size() != size.x:
			issues.append(LevelIssue.error(&"bad_terrain",
					"Тайлы уровня испорчены: строка %d" % (y + 1)))
			return false
		tiles.append_array(row)
	return true


## Объект из JSON. Испорченный пропускается с ошибкой; свойства — канонические
## (незнакомые остаются как есть — о них скажут сборка и проверка)
func _read_object(item: Variant, is_hint: bool, issues: Array[LevelIssue]) -> void:
	if not item is Dictionary:
		issues.append(LevelIssue.error(&"bad_object", "Объект уровня испорчен: это не словарь"))
		return
	var type: Variant = LevelCatalog.HINT_TYPE if is_hint else item.get("type")
	var at: Variant = _cell(item.get("at"))
	var off: Variant = _cell(item.get("off", [0, 0]))
	if not type is String or at == null or off == null:
		issues.append(LevelIssue.error(&"bad_object",
				"Объект уровня испорчен: нет типа или клетки (%s)" % JSON.stringify(item)))
		return
	# Сдвиг больше клетки — переносим в клетку, чтобы запись была одна
	var placed: Dictionary = LevelCatalog.place(type, Vector2i(LevelCatalog.world_position(type, at, off)))
	var props: Dictionary = {}
	var raw_props: Dictionary = _dictionary(item.get("props"))
	for name: Variant in raw_props:
		var value: Variant = _canonical(type, str(name), raw_props[name], placed["at"], issues)
		if value != null:
			props[str(name)] = value
	add_object(type, placed["at"], placed["off"], props)


## Каноническое значение свойства; совпадает со значением по умолчанию или не того
## вида — null (по умолчанию — молча, не тот вид — с ошибкой)
static func _canonical(type: String, name: String, value: Variant, at: Vector2i,
		issues: Array[LevelIssue]) -> Variant:
	var spec: Dictionary = LevelCatalog.prop_spec(type, name)
	if spec.is_empty():
		return LevelJson.canonical(value)
	var problem: String = LevelCatalog.type_error(spec, value)
	if problem != "":
		issues.append(LevelIssue.error(&"bad_prop_value",
				"%s: свойство «%s» — %s" % [LevelCatalog.get_entry(type)["title"], spec["title"], problem], at))
		return null
	var canonical: Variant = LevelCatalog.from_scene(spec, LevelCatalog.to_scene(spec, value))
	if canonical == spec["default"]:
		return null
	return canonical


## Порядок объектов для sort_objects
static func _object_less(a: Dictionary, b: Dictionary) -> bool:
	var a_at: Vector2i = a["at"]
	var b_at: Vector2i = b["at"]
	if a_at != b_at:
		return a_at.x < b_at.x if a_at.x != b_at.x else a_at.y < b_at.y
	if a["type"] != b["type"]:
		return a["type"] < b["type"]
	var a_off: Vector2i = a["off"]
	var b_off: Vector2i = b["off"]
	if a_off != b_off:
		return a_off.x < b_off.x if a_off.x != b_off.x else a_off.y < b_off.y
	return LevelJson.write_inline(a["props"]) < LevelJson.write_inline(b["props"])


## Миграции по очереди, от версии файла до CURRENT_VERSION. Пока версия одна —
## их нет; следующая: if from < 2: raw = _migrate_v1(raw)
static func _migrate(raw: Dictionary, _from: int) -> Dictionary:
	raw["version"] = CURRENT_VERSION
	return raw


## [x, y] из целых чисел → Vector2i, иначе null
static func _cell(value: Variant) -> Variant:
	if not value is Array or value.size() != 2:
		return null
	for axis: Variant in value:
		if not (axis is float or axis is int) or float(axis) != floorf(float(axis)):
			return null
	return Vector2i(int(value[0]), int(value[1]))


static func _dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


static func _array(value: Variant) -> Array:
	return value if value is Array else []


static func _string(value: Variant) -> String:
	return value if value is String else ""
