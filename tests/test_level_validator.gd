extends SceneTree

## Тест проверки уровня (core/level_format/level_validator.gd): на каждое правило —
## маленький уровень, собранный в коде, и ожидаемый код проблемы. Старт и финиш ровно
## по одному, провалы по категориям с кофе, птицей и транспортом, края провала,
## подъёмы, люки, туристы, самокат, уступы у голубя, транспорт, подсказки, границы,
## каталог (типы, свойства, пределы, лимиты), next_level. Таблица провалов в CLAUDE.md —
## та, что считает JumpModel. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_level_validator.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md): классы — через load().

const WIDTH: int = 120
const ROAD_ROW: int = 20
const SANDBOX: String = "res://levels/sandbox/level_sandbox.tscn"
const CLAUDE_MD: String = "res://CLAUDE.md"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var data_script: GDScript
var validator_script: GDScript
var jump_script: GDScript
var tiles: GDScript


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	data_script = load("res://core/level_format/level_data.gd")
	validator_script = load("res://core/level_format/level_validator.gd")
	jump_script = load("res://core/level_format/jump_model.gd")
	tiles = load("res://core/level_format/level_tiles.gd")
	test_base()
	test_start_finish()
	test_gaps()
	test_rises()
	test_manholes()
	test_people()
	test_transport()
	test_hints()
	test_catalog()
	test_table()
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


# ---------- Уровни для проверки ----------

## Ровная дорога (2 ряда) шириной WIDTH, старт в начале, флаг финиша в конце
func level() -> RefCounted:
	var data: RefCounted = data_script.new()
	var cells: Dictionary = {}
	for x: int in WIDTH:
		cells[Vector2i(x, ROAD_ROW)] = tiles.Kind.GROUND
		cells[Vector2i(x, ROAD_ROW + 1)] = tiles.Kind.GROUND
	data.set_cells(cells)
	data.add_object("start", Vector2i(2, ROAD_ROW - 1))
	data.add_object("finish_flag", Vector2i(WIDTH - 5, ROAD_ROW - 1))
	return data


## Провал: убрать столбцы from..from + count − 1
func cut(data: RefCounted, from: int, count: int) -> void:
	var cells: Dictionary = data.used_cells()
	for cell: Vector2i in cells.keys():
		if cell.x >= from and cell.x < from + count:
			cells.erase(cell)
	data.set_cells(cells)


## Поднять землю в столбцах from..to − 1 на height тайлов (kind — вид клеток)
func raise(data: RefCounted, from: int, to: int, height: int, row: int = ROAD_ROW) -> void:
	put(data, from, to, row - height, row - 1, tiles.Kind.GROUND)


## Заполнить прямоугольник клеток видом kind
func put(data: RefCounted, from: int, to: int, top: int, bottom: int, kind: int) -> void:
	var cells: Dictionary = data.used_cells()
	for x: int in range(from, to):
		for y: int in range(top, bottom + 1):
			cells[Vector2i(x, y)] = kind
	data.set_cells(cells)


## Транспорт ровно над провалом from..from + count − 1 (как в CLAUDE.md)
func bridge(data: RefCounted, from: int, count: int, props: Dictionary = {}) -> void:
	# Точка ГАЗели (длина 80) — середина крыши: край провала + 40; клетка — без точки привязки 8
	var local_x: int = from * 16 + 40 - 8
	var at_x: int = floori(local_x / 16.0)
	var off_x: int = local_x - at_x * 16
	var all_props: Dictionary = {"offset": [count * 16 - 80, 0]}
	all_props.merge(props)
	data.add_object("gazelle", Vector2i(at_x, ROAD_ROW - 1), Vector2i(off_x, 0), all_props)


func validate(data: RefCounted, speed: float = 1.2, strict: bool = false, path: String = "") -> Array:
	var validator: RefCounted = validator_script.new(speed)
	validator.strict = strict
	validator.level_path = path
	return validator.validate(data)


func codes(issues: Array) -> Array[String]:
	var result: Array[String] = []
	for issue: RefCounted in issues:
		result.append(String(issue.code))
	return result


## Проверка: среди проблем есть code (и это ошибка или предупреждение — as_error)
func expect(data: RefCounted, code: String, as_error: bool, text: String, strict: bool = false) -> void:
	var issues: Array = validate(data, 1.2, strict)
	for issue: RefCounted in issues:
		if String(issue.code) == code:
			check(issue.is_error() == as_error, "%s → %s: %s" % [text, code, issue.text])
			return
	check(false, "%s → ждали %s, а есть %s" % [text, code, codes(issues)])


## Проверка: у уровня нет ни одной проблемы
func expect_clean(data: RefCounted, text: String, speed: float = 1.2) -> void:
	var issues: Array = validate(data, speed)
	check(issues.is_empty(), "%s — без замечаний %s" % [text, codes(issues)])


# ---------- Правила ----------

func test_base() -> void:
	print("Ровный уровень")
	for speed: float in [1.0, 1.2, 1.6]:
		expect_clean(level(), "скорость %.1f" % speed, speed)


func test_start_finish() -> void:
	print("Старт и финиш — ровно по одному")
	var data: RefCounted = level()
	data.objects.erase(data.objects_of("start")[0])
	expect(data, "no_start", true, "без старта")
	data = level()
	data.add_object("finish_gates", Vector2i(WIDTH - 10, ROAD_ROW - 1))
	expect(data, "many_finish", true, "два финиша")
	data = level()
	data.objects.erase(data.objects_of("finish_flag")[0])
	expect(data, "no_finish", true, "без финиша")
	data = level()
	data.add_object("start", Vector2i(5, ROAD_ROW - 1))
	expect(data, "many_start", true, "два старта")
	var empty: RefCounted = data_script.new()
	empty.add_object("start", Vector2i(0, 0))
	empty.add_object("finish_flag", Vector2i(5, 0))
	expect(empty, "no_ground", true, "без земли")


func test_gaps() -> void:
	print("Провалы")
	var data: RefCounted = level()
	cut(data, 30, 8)
	expect_clean(data, "8 тайлов — обычный прыжок")
	data = level()
	cut(data, 30, 9)
	expect(data, "gap_between_categories", false, "9 тайлов")
	var issues: Array = validate(data)
	check(issues[0].cell == Vector2i(30, ROAD_ROW), "у проблемы провала — клетка у его левого края")
	data = level()
	cut(data, 30, 11)
	expect(data, "gap_too_wide", true, "11 тайлов без кофе")
	data.add_object("coffee_cup", Vector2i(20, ROAD_ROW - 1))
	expect_clean(data, "11 тайлов с кофе")
	data = level()
	cut(data, 30, 10)
	data.add_object("coffee_cup", Vector2i(20, ROAD_ROW - 1))
	expect(data, "gap_coffee_opens", true, "10 тайлов, а рядом кофе")
	data = level()
	cut(data, 30, 16)
	data.add_object("omsk_bird", Vector2i(25, ROAD_ROW - 1))
	expect_clean(data, "16 тайлов с птицей")
	data = level()
	cut(data, 30, 22)
	bridge(data, 30, 22)
	expect_clean(data, "22 тайла с ГАЗелью над провалом")
	data = level()
	cut(data, 30, 18)
	bridge(data, 30, 18)
	data.add_object("omsk_bird", Vector2i(25, ROAD_ROW - 1))
	expect(data, "gap_transport_jumpable", true, "18 тайлов для транспорта, а рядом птица")
	data = level()
	cut(data, 30, 6)
	raise(data, 36, 60, 1)
	expect(data, "gap_edges_uneven", false, "дальний край на тайл выше")
	data = level()
	cut(data, 30, 6)
	raise(data, 36, 60, 4)
	expect(data, "gap_edge_too_high", true, "дальний край на 4 тайла выше")


func test_rises() -> void:
	print("Подъёмы")
	var data: RefCounted = level()
	raise(data, 40, 60, 2)
	expect_clean(data, "2 тайла")
	data = level()
	raise(data, 40, 60, 3)
	expect(data, "step_high", false, "3 тайла")
	data = level()
	raise(data, 40, 60, 4)
	expect(data, "step_too_high", true, "4 тайла")
	data = level()
	put(data, 40, 43, ROAD_ROW - 4, ROAD_ROW - 4, tiles.Kind.PLATFORM)
	expect_clean(data, "платформа на 4 тайла выше — не уступ")
	data = level()
	put(data, 40, 43, ROAD_ROW - 6, ROAD_ROW - 5, tiles.Kind.GROUND)
	expect_clean(data, "висящая земля, под ней проход — не уступ")
	data = level()
	put(data, WIDTH - 1, WIDTH, ROAD_ROW - 5, ROAD_ROW - 1, tiles.Kind.WALL)
	expect_clean(data, "стена за финишем — не на пути")


func test_manholes() -> void:
	print("Люки")
	var data: RefCounted = level()
	cut(data, 50, 4)
	data.add_object("manhole", Vector2i(50, ROAD_ROW - 1))
	expect_clean(data, "люк над дырой в 4 тайла")
	data = level()
	cut(data, 50, 3)
	data.add_object("manhole", Vector2i(50, ROAD_ROW - 1), Vector2i.ZERO, {"width_tiles": 3})
	expect_clean(data, "люк в 3 тайла")
	data = level()
	cut(data, 50, 4)
	data.add_object("manhole", Vector2i(51, ROAD_ROW - 1))
	expect(data, "manhole_hole_mismatch", true, "люк сдвинут от дыры")
	data = level()
	data.add_object("manhole", Vector2i(50, ROAD_ROW - 1))
	expect(data, "manhole_no_hole", true, "люк без дыры")
	data = level()
	cut(data, 50, 4)
	data.add_object("manhole", Vector2i(50, ROAD_ROW - 1), Vector2i(4, 0))
	expect(data, "manhole_off_grid", true, "люк не по сетке")


func test_people() -> void:
	print("Туристы, самокат, голубь")
	var data: RefCounted = level()
	data.add_object("tourist", Vector2i(10, ROAD_ROW - 1))
	expect_clean(data, "турист на ровной земле")
	data = level()
	cut(data, 33, 4)
	data.add_object("tourist", Vector2i(31, ROAD_ROW - 1))
	expect(data, "tourist_path", true, "турист у края провала")
	data = level()
	data.add_object("tourist", Vector2i(10, 4))
	expect(data, "not_on_ground", true, "турист высоко над землёй")
	data = level()
	cut(data, 30, 5)
	cut(data, 37, 5)
	data.add_object("scooter", Vector2i(35, ROAD_ROW - 1))
	expect(data, "scooter_path_short", false, "самокат на островке в 2 тайла")
	data = level()
	raise(data, 20, 22, 4)
	data.add_object("pigeon", Vector2i(14, ROAD_ROW - 1))
	expect(data, "enemy_ledge", false, "голубь у уступа в 4 тайла")


func test_transport() -> void:
	print("Транспорт")
	var data: RefCounted = level()
	data.add_object("gazelle", Vector2i(10, ROAD_ROW - 1))
	expect(data, "transport_hits_ground", true, "ГАЗель на дороге, а не в провале")
	data = level()
	cut(data, 30, 22)
	bridge(data, 30, 22, {"speed_ratio": 0.64})
	expect(data, "transport_fast", false, "speed_ratio 0.64 — в середине пути быстрее героя")


func test_hints() -> void:
	print("Подсказки и границы")
	var data: RefCounted = level()
	data.add_object("hint_zone", Vector2i(5, ROAD_ROW - 1), Vector2i.ZERO, {"preset": "custom"})
	expect(data, "hint_custom_no_text", true, "своя подсказка без текста")
	data = level()
	data.add_object("hint_zone", Vector2i(5, ROAD_ROW + 1), Vector2i.ZERO, {"size": [2, 1]})
	expect(data, "hint_in_ground", true, "зона в земле")
	data = level()
	data.add_object("hint_zone", Vector2i(WIDTH - 3, ROAD_ROW - 1))
	expect(data, "hint_out_of_bounds", true, "зона за краем уровня")
	data = level()
	data.add_object("token", Vector2i(WIDTH + 20, ROAD_ROW - 1))
	expect(data, "out_of_bounds", true, "жетон за краем уровня")


func test_catalog() -> void:
	print("Каталог: типы, свойства, лимиты, next_level")
	var data: RefCounted = level()
	data.add_object("dragon", Vector2i(10, ROAD_ROW - 1))
	expect(data, "unknown_type", true, "незнакомый тип")
	data = level()
	data.add_object("token", Vector2i(10, ROAD_ROW - 1), Vector2i.ZERO, {"color": 1})
	expect(data, "unknown_prop", true, "незнакомое свойство")
	data = level()
	data.add_object("pigeon", Vector2i(10, ROAD_ROW - 1), Vector2i.ZERO, {"patrol_distance": 500})
	expect(data, "prop_range", false, "свойство вне пределов — у нашего уровня предупреждение")
	expect(data, "prop_range", true, "у уровня игрока — ошибка", true)
	data = level()
	data.objects_of("finish_flag")[0]["props"]["next_level"] = SANDBOX
	expect(data, "hidden_prop", true, "next_level у уровня игрока", true)
	data = level()
	data.add_object("manhole", Vector2i(50, ROAD_ROW - 1), Vector2i.ZERO, {"width_tiles": "широкий"})
	expect(data, "bad_prop_value", true, "значение не того вида")
	data = level()
	for i: int in 11:
		data.add_object("coffee_shop", Vector2i(5 + i * 4, ROAD_ROW - 1))
	expect(data, "type_limit", true, "11 кофеен")
	data = level()
	for i: int in 17:
		data.add_object("token", Vector2i(5 + i, ROAD_ROW - 2))
		data.add_object("paz", Vector2i(5 + i * 6, ROAD_ROW - 1))
	expect(data, "group_limit", true, "17 машин")
	data = level()
	data.objects_of("finish_flag")[0]["props"]["next_level"] = "res://levels/main/nope.tscn"
	var issues: Array = validate(data, 1.2, false, SANDBOX)
	check(codes(issues).has("next_level_missing"), "next_level на несуществующий файл — ошибка")


func test_table() -> void:
	print("Таблица провалов")
	var table: String = jump_script.gap_table()
	print(table)
	check(table.contains("| ≥ 21 | ≥ 336 |"), "транспорт начинается с 21 тайла")
	check(table.contains("≥ 28 тайлов (448)"), "оба бонуса перестают перекрывать провал с 28 тайлов")
	check(FileAccess.get_file_as_string(CLAUDE_MD).contains(table),
			"в CLAUDE.md та же таблица, что считает JumpModel (иначе вставь её из вывода выше)")
