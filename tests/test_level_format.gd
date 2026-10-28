extends SceneTree

## Тест формата уровня JSON (core/level_format/level_data.gd и соседи): сжатие строк тайлов,
## автокрая, канонический текст (порядок ключей и объектов, дробные числа, свойства
## по умолчанию не пишутся), хэш (не зависит от meta, известное значение — одинаково на
## любой платформе), «пройден автором», версии и испорченные файлы. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_level_format.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md): классы — через load().

## Хэш уровня из sample(). Поменялся — значит, поменялся канонический текст: старые
## уровни потеряют «пройден автором». Так можно только вместе с новой версией формата
const SAMPLE_HASH: String = "4cc8a2bee989ff498c59a78fd5332d6881f46f250d23cd06456cf132f55f9253"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var data_script: GDScript
var tiles: GDScript


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	data_script = load("res://core/level_format/level_data.gd")
	tiles = load("res://core/level_format/level_tiles.gd")
	test_rle()
	test_autotile()
	test_canonical()
	test_hash()
	test_verified()
	test_versions()
	test_broken()
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


## Небольшой уровень со всем, что бывает в формате
func sample() -> RefCounted:
	var data: RefCounted = data_script.new()
	data.id = "sample01"
	data.title = "Проба"
	data.author = "Тест"
	data.district = "central"
	var cells: Dictionary = {}
	for x: int in 30:
		if x < 10 or x > 13:
			cells[Vector2i(x, 20)] = tiles.Kind.GROUND
			cells[Vector2i(x, 21)] = tiles.Kind.GROUND
	cells[Vector2i(25, 19)] = tiles.Kind.WALL
	for x: int in range(15, 18):
		cells[Vector2i(x, 16)] = tiles.Kind.PLATFORM
	data.set_cells(cells)
	data.add_object("token", Vector2i(5, 19), Vector2i.ZERO, {"tier": "gold"})
	data.add_object("start", Vector2i(1, 19))
	data.add_object("gazelle", Vector2i(11, 19), Vector2i(3, 0), {"speed_ratio": 0.5, "offset": [32, 0]})
	data.add_object("finish_gates", Vector2i(28, 19))
	data.add_object("hint_zone", Vector2i(0, 19), Vector2i.ZERO, {"preset": "run", "size": [6, 4]})
	return data


func parse(text: String) -> Array:
	var issues: Array = issue_list()
	var data: RefCounted = data_script.parse(text, issues)
	return [data, issues]


## Пустой Array[LevelIssue] (class_name здесь не пишем)
func issue_list() -> Array:
	return Array([], TYPE_OBJECT, &"RefCounted", load("res://core/level_format/level_issue.gd"))


func codes(issues: Array) -> Array[StringName]:
	var result: Array[StringName] = []
	for issue: RefCounted in issues:
		result.append(issue.code)
	return result


func test_rle() -> void:
	print("Строки тайлов: сжатие и разбор")
	var row: PackedByteArray = PackedByteArray([0, 0, 0, 1, 1, 2, 3, 3, 3, 3, 0])
	var text: String = tiles.encode_row(row)
	check(text == "3.2#W4=.", "сжатие: " + text)
	check(tiles.decode_row(text, row.size()) == row, "разбор — та же строка")
	var long_row: PackedByteArray = PackedByteArray()
	long_row.resize(216)
	check(tiles.encode_row(long_row) == "216.", "длинная пустая строка")
	check(tiles.decode_row("216.", 216) == long_row, "и обратно")
	for bad: String in ["3", "2x", "0.", "5.", "3.3."]:
		check(tiles.decode_row(bad, 4).is_empty(), "испорченная строка «%s» — пусто" % bad)


func test_autotile() -> void:
	print("Автокрая: клетка атласа по соседям")
	var g: int = tiles.Kind.GROUND
	var single: Dictionary = {Vector2i(0, 0): g}
	check(tiles.autotile(single, Vector2i(0, 0)) == Vector2i(3, 3), "одиночная — (3, 3)")
	var block: Dictionary = {}
	for x: int in 3:
		for y: int in 3:
			block[Vector2i(x, y)] = g
	check(tiles.autotile(block, Vector2i(0, 0)) == Vector2i(0, 0), "левый верхний угол")
	check(tiles.autotile(block, Vector2i(1, 0)) == Vector2i(1, 0), "верх")
	check(tiles.autotile(block, Vector2i(2, 2)) == Vector2i(2, 2), "правый нижний угол")
	check(tiles.autotile(block, Vector2i(1, 1)) == Vector2i(1, 1), "середина")
	var strip: Dictionary = {Vector2i(0, 0): g, Vector2i(1, 0): g, Vector2i(2, 0): g}
	check(tiles.autotile(strip, Vector2i(0, 0)) == Vector2i(0, 3), "полоска: левый конец")
	check(tiles.autotile(strip, Vector2i(1, 0)) == Vector2i(1, 3), "полоска: середина")
	var column: Dictionary = {Vector2i(0, 0): g, Vector2i(0, 1): g}
	check(tiles.autotile(column, Vector2i(0, 0)) == Vector2i(3, 0), "столбик: верх")
	var p: int = tiles.Kind.PLATFORM
	var planks: Dictionary = {Vector2i(0, 0): p, Vector2i(1, 0): p, Vector2i(2, 0): p, Vector2i(5, 0): p}
	check(tiles.autotile(planks, Vector2i(0, 0)) == tiles.PLATFORM_LEFT, "платформа: левый конец")
	check(tiles.autotile(planks, Vector2i(1, 0)) == tiles.PLATFORM_MIDDLE, "платформа: середина")
	check(tiles.autotile(planks, Vector2i(2, 0)) == tiles.PLATFORM_RIGHT, "платформа: правый конец")
	check(tiles.autotile(planks, Vector2i(5, 0)) == tiles.PLATFORM_MIDDLE, "одна доска — середина")
	var wall: Dictionary = {Vector2i(0, 0): tiles.Kind.WALL, Vector2i(1, 0): g}
	check(tiles.autotile(wall, Vector2i(1, 0)) == Vector2i(3, 3), "стена — не сосед для земли")
	for atlas: Vector2i in [Vector2i(0, 0), Vector2i(3, 3), Vector2i(4, 0), Vector2i(6, 0)]:
		var kind: int = tiles.kind_of(atlas)
		check(kind >= 0, "вид клетки атласа %s узнаётся" % atlas)
	check(tiles.kind_of(Vector2i(5, 2)) == -1, "пустая клетка атласа — не узнаётся")


func test_canonical() -> void:
	print("Канонический текст")
	var data: RefCounted = sample()
	var text: String = data.to_json()
	check(text.begins_with("{\n\t\"format\": \"omsk_level\",\n\t\"version\": 1,\n\t\"meta\": {"),
			"сначала format, version, meta")
	check(text.find("\"terrain\"") < text.find("\"objects\"") and text.find("\"objects\"") < text.find("\"hints\""),
			"потом terrain, objects, hints")
	check(text.contains("\t\t\t\"25.W4.\",\n"), "строка тайлов — отдельной строкой файла")
	check(text.contains("{\"type\": \"start\", \"at\": [1, 19]}"), "объект — одной строкой, без пустых props")
	check(text.contains("\"props\": {\"offset\": [32, 0], \"speed_ratio\": 0.5}"),
			"свойства — по алфавиту, дробное без хвоста")
	check(text.find("\"start\"") < text.find("\"token\"") and text.find("\"token\"") < text.find("\"gazelle\""),
			"объекты слева направо, а не в порядке добавления")
	var again: Array = parse(text)
	check(again[0] != null and again[0].to_json() == text, "прочитали и записали — тот же текст")
	check((again[1] as Array).is_empty(), "без замечаний")

	# Тот же уровень: объекты в другом порядке и с «шумными» числами
	var raw: Dictionary = JSON.parse_string(text)
	raw["objects"].reverse()
	raw["objects"][1]["props"] = {"speed_ratio": 0.5000000001, "offset": [32.0, 0.0], "pause_time": 0.15}
	var noisy: Array = parse(JSON.stringify(raw))
	check(noisy[0] != null and noisy[0].to_json() == text,
			"другой порядок, 0.5000000001 и pause_time по умолчанию — тот же текст")

	var props: Dictionary = data.objects_of("gazelle")[0]["props"]
	props["speed_ratio"] = 0.6
	var defaults: Array = parse(data.to_json())
	check(not defaults[0].objects_of("gazelle")[0]["props"].has("speed_ratio"),
			"свойство по умолчанию при чтении выбрасывается")

	var shifted: Dictionary = JSON.parse_string(text)
	shifted["objects"][0]["at"] = [0, 19]
	shifted["objects"][0]["off"] = [20, 0]
	var moved: Array = parse(JSON.stringify(shifted))
	var start: Dictionary = moved[0].objects_of("start")[0]
	check(start["at"] == Vector2i(1, 19) and start["off"] == Vector2i(4, 0),
			"сдвиг больше клетки переносится в клетку")


func test_hash() -> void:
	print("Хэш содержимого")
	var data: RefCounted = sample()
	var sample_hash: String = data.content_hash()
	print("  хэш пробного уровня: ", sample_hash)
	check(sample_hash.length() == 64, "sha256")
	check(SAMPLE_HASH == sample_hash, "известное значение — тот же хэш на любой платформе")
	data.title = "Другое название"
	data.modified = "2026-10-28T20:00:00"
	check(data.content_hash() == sample_hash, "meta на хэш не влияет")
	var cells: Dictionary = data.used_cells()
	cells[Vector2i(12, 20)] = tiles.Kind.GROUND
	data.set_cells(cells)
	check(data.content_hash() != sample_hash, "тайл изменился — хэш другой")
	var other: RefCounted = sample()
	other.objects_of("token")[0]["props"] = {}
	check(other.content_hash() != sample_hash, "свойство изменилось — хэш другой")
	check(JSON.parse_string(sample().to_json())["meta"]["hash"] == sample_hash, "хэш записан в meta")


func test_verified() -> void:
	print("«Пройден автором»")
	var data: RefCounted = sample()
	data.verified = true
	var kept: Array = parse(data.to_json())
	check(kept[0].verified, "содержимое не менялось — отметка на месте")
	var raw: Dictionary = JSON.parse_string(data.to_json())
	raw["terrain"]["rows"][0] = "15.=14."
	var changed: Array = parse(JSON.stringify(raw))
	check(changed[0] != null and not changed[0].verified, "содержимое изменили в файле — отметка снята")
	check(codes(changed[1]) == [&"hash_mismatch"], "и предупреждение об этом")


func test_versions() -> void:
	print("Версии")
	var raw: Dictionary = JSON.parse_string(sample().to_json())
	raw.erase("version")
	var no_version: Array = parse(JSON.stringify(raw))
	check(no_version[0] != null and no_version[0].to_json() == sample().to_json(),
			"без version — версия 1, записывается текущая")
	raw["version"] = 0
	check(parse(JSON.stringify(raw))[0] != null, "версия 0 — как 1")
	raw["version"] = data_script.CURRENT_VERSION + 1
	var newer: Array = parse(JSON.stringify(raw))
	check(newer[0] == null and codes(newer[1]) == [&"too_new"], "из более новой игры — понятная ошибка")
	check(not (newer[1][0].text as String).is_empty(), "текст: " + newer[1][0].text)


func test_broken() -> void:
	print("Испорченные файлы")
	var junk: Array = parse("{\"format\": \"omsk_level\", ")
	check(junk[0] == null and codes(junk[1]) == [&"bad_json"], "не JSON")
	var alien: Array = parse("{\"format\": \"other\", \"version\": 1}")
	check(alien[0] == null and codes(alien[1]) == [&"not_level"], "чужой формат")
	var raw: Dictionary = JSON.parse_string(sample().to_json())
	raw["terrain"]["rows"].pop_back()
	var short: Array = parse(JSON.stringify(raw))
	check(short[0] == null and codes(short[1]) == [&"bad_terrain"], "строк меньше размера")
	raw = JSON.parse_string(sample().to_json())
	raw["terrain"]["rows"][1] = "29#"
	var narrow: Array = parse(JSON.stringify(raw))
	check(narrow[0] == null and codes(narrow[1]) == [&"bad_terrain"], "строка короче ширины")
	raw = JSON.parse_string(sample().to_json())
	raw["objects"].append("мусор")
	raw["objects"].append({"type": "token"})
	raw["objects"][1]["props"] = {"tier": "platinum"}
	var partly: Array = parse(JSON.stringify(raw))
	check(partly[0] != null and partly[0].objects.size() == 4, "испорченные объекты пропущены, целые на месте")
	check(codes(partly[1]) == [&"bad_prop_value", &"bad_object", &"bad_object"],
			"об этом сказано: %s" % [codes(partly[1])])
	raw = JSON.parse_string(sample().to_json())
	raw["objects"].append({"type": "dragon", "at": [3, 19], "props": {"fire": 1.5}})
	raw["objects"][0]["props"] = {"color": "red"}
	var unknown: Array = parse(JSON.stringify(raw))
	check(unknown[0] != null and unknown[0].objects_of("dragon").size() == 1,
			"незнакомый тип остаётся (о нём скажут сборка и проверка)")
	check(parse(unknown[0].to_json())[0].to_json() == unknown[0].to_json(),
			"и переживает запись и чтение")
	check(unknown[0].to_json().contains("\"fire\": 1.5"), "незнакомое дробное свойство не округляется до целого")
