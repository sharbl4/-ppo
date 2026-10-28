extends SceneTree

## Тест паритета сцены и JSON (core/level_format/level_serializer.gd + level_builder.gd):
## - песочница → JSON → сборка: те же тайлы (клетка, атлас), те же объекты (тип, точка)
##   и те же значения всех полей их скриптов;
## - JSON → сборка → JSON: тот же текст (и для уровня, где у каждого свойства из каталога
##   значение не по умолчанию);
## - сериализатор предупреждает о том, что в JSON не попадёт.
## Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_level_parity.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md): классы — через load().

const SANDBOX: String = "res://levels/sandbox/level_sandbox.tscn"
const SANDBOX_JSON: String = "res://levels/sandbox/level_sandbox.json"
const TEXT_VALUE: String = "Проверка"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var data_script: GDScript
var builder_script: GDScript
var serializer_script: GDScript
var catalog: GDScript
var metrics: GDScript
var tiles: GDScript


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	data_script = load("res://core/level_format/level_data.gd")
	builder_script = load("res://core/level_format/level_builder.gd")
	serializer_script = load("res://core/level_format/level_serializer.gd")
	catalog = load("res://core/level_format/level_catalog.gd")
	metrics = load("res://core/level_format/object_metrics.gd")
	tiles = load("res://core/level_format/level_tiles.gd")
	test_sandbox()
	test_every_prop()
	test_warnings()
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func serialize(level: Node, path: String) -> Array:
	var serializer: RefCounted = serializer_script.new()
	var data: RefCounted = serializer.serialize(level, path)
	return [data, serializer.issues]


func build(data: RefCounted, path: String) -> Array:
	var builder: RefCounted = builder_script.new()
	var level: Node2D = builder.build(data, path)
	return [level, builder.issues]


func print_issues(issues: Array) -> void:
	for issue: RefCounted in issues:
		print("    ", issue.describe())


func codes(issues: Array) -> Array[String]:
	var result: Array[String] = []
	for issue: RefCounted in issues:
		result.append(String(issue.code))
	return result


func test_sandbox() -> void:
	print("Песочница → JSON → сборка")
	var sandbox: Node = load(SANDBOX).instantiate()
	var serialized: Array = serialize(sandbox, SANDBOX)
	var data: RefCounted = serialized[0]
	print_issues(serialized[1])
	check((serialized[1] as Array).is_empty(), "песочница переводится в JSON без замечаний")
	var built: Array = build(data, SANDBOX_JSON)
	var level: Node2D = built[0]
	check((built[1] as Array).is_empty(), "и собирается без замечаний")

	compare_tiles(sandbox.get_node("Ground"), level.get_node("Ground"))
	compare_objects(sandbox, level)

	var text: String = data.to_json()
	var again: Array = serialize(level, SANDBOX)
	check(again[0].to_json() == text, "JSON → сборка → JSON: тот же текст")
	var issues: Array = Array([], TYPE_OBJECT, &"RefCounted", load("res://core/level_format/level_issue.gd"))
	check(data_script.parse(text, issues).to_json() == text, "JSON → чтение → JSON: тот же текст")
	print("  песочница в JSON: %d байт, %d тайлов, %d объектов"
			% [text.to_utf8_buffer().size(), data.used_cells().size(), data.all_objects().size()])
	sandbox.free()
	level.free()


## Тайлы: те же клетки, тот же атлас и вариант
func compare_tiles(expected: TileMapLayer, actual: TileMapLayer) -> void:
	var cells: Array[Vector2i] = expected.get_used_cells()
	check(actual.get_used_cells().size() == cells.size(), "тайлов столько же: %d" % cells.size())
	var different: Array[Vector2i] = []
	for cell: Vector2i in cells:
		if actual.get_cell_source_id(cell) != expected.get_cell_source_id(cell) \
				or actual.get_cell_atlas_coords(cell) != expected.get_cell_atlas_coords(cell) \
				or actual.get_cell_alternative_tile(cell) != expected.get_cell_alternative_tile(cell):
			different.append(cell)
	check(different.is_empty(), "каждый тайл тот же (различий: %d %s)" % [different.size(), different.slice(0, 5)])


## Объекты: тот же набор (тип, точка) и те же значения полей скриптов и meta
func compare_objects(expected_level: Node, actual_level: Node) -> void:
	var expected: Array[Dictionary] = describe_objects(expected_level)
	var actual: Array[Dictionary] = describe_objects(actual_level)
	check(actual.size() == expected.size(), "объектов столько же: %d" % expected.size())
	for i in mini(expected.size(), actual.size()):
		var a: Dictionary = expected[i]
		var b: Dictionary = actual[i]
		var label: String = "%s %s" % [a["type"], a["position"]]
		if a["type"] != b["type"] or a["position"] != b["position"]:
			check(false, "%s: собран как %s %s" % [label, b["type"], b["position"]])
			continue
		var differences: PackedStringArray = []
		for name: String in a["values"]:
			if not same(a["values"][name], b["values"].get(name)):
				differences.append("%s: %s → %s" % [name, a["values"][name], b["values"].get(name)])
		check(differences.is_empty(), "%s: поля те же %s" % [label, ", ".join(differences)])


## Объекты уровня (герой — старт): тип, точка, поля скрипта и meta, по порядку
func describe_objects(level: Node) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var stack: Array[Node] = [level]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child: Node in node.get_children():
			if child.scene_file_path == "":
				stack.append(child)
				continue
			var type: String = catalog.type_for_scene(child.scene_file_path)
			if type == "":
				continue
			var values: Dictionary = metrics.script_values(child)
			for meta: StringName in child.get_meta_list():
				values["meta:" + meta] = child.get_meta(meta)
			result.append({"type": type, "position": serializer_script.level_position(level, child),
					"values": values})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["type"] != b["type"]:
			return a["type"] < b["type"]
		if a["position"].x != b["position"].x:
			return a["position"].x < b["position"].x
		return a["position"].y < b["position"].y)
	return result


## Уровень, где у каждого свойства каждого типа значение не по умолчанию
func test_every_prop() -> void:
	print("Каждое свойство каталога: JSON → сборка → JSON")
	var data: RefCounted = data_script.new()
	var cells: Dictionary = {}
	for x: int in 400:
		cells[Vector2i(x, 20)] = tiles.Kind.GROUND
	data.set_cells(cells)
	var x: int = 2
	for type: String in catalog.TYPES:
		var props: Dictionary = {}
		var entry_props: Dictionary = catalog.TYPES[type]["props"]
		for name: String in entry_props:
			props[name] = other_value(entry_props[name])
		data.add_object(type, Vector2i(x, 19), Vector2i(3, 5), props)
		x += 16
	var text: String = data.to_json()
	var built: Array = build(data, user_dir.path("levels/every_prop.json"))
	check((built[1] as Array).is_empty(), "собран без замечаний")
	var again: Array = serialize(built[0], user_dir.path("levels/every_prop.json"))
	print_issues(again[1])
	again[0].id = data.id
	check(again[0].to_json() == text, "тот же текст (все свойства и сдвиги дошли до сцены и обратно)")
	(built[0] as Node).free()


## Значение свойства не по умолчанию и в пределах
func other_value(spec: Dictionary) -> Variant:
	match spec["kind"]:
		"int":
			return spec["max"] if spec["default"] != spec["max"] else spec["min"]
		"float":
			return spec["max"] if spec["default"] != spec["max"] else spec["min"]
		"bool":
			return not spec["default"]
		"enum":
			for name: String in spec["values"]:
				if name != spec["default"]:
					return name
		"text":
			return TEXT_VALUE
		"vector", "tile_size":
			return spec["max"]
	return spec["default"]


func test_warnings() -> void:
	print("Что в JSON не попадёт — предупреждение")
	var level: Node = load(SANDBOX).instantiate()
	var token: Node2D = level.get_node("Pickups/Token1")
	token.position += Vector2(0.5, 0.0)
	token.set("bob_height", 9.0)
	token.owner = null
	level.get_node("Pickups").remove_child(token)
	level.get_node("Enemies").add_child(token)
	var hint: Node2D = level.get_node("Hints/HintRun")
	hint.set("size", Vector2(150, 96))
	var platform: Node2D = load("res://objects/platforms/moving_platform.tscn").instantiate()
	level.get_node("Platforms").add_child(platform)
	var ground: TileMapLayer = level.get_node("Ground")
	ground.set_cell(Vector2i(0, 20), 0, Vector2i(1, 1))
	var found: Array[String] = codes(serialize(level, SANDBOX)[1])
	found.sort()
	print("    ", found)
	check(found == ["fractional_position", "hand_tile", "inexact_prop", "lost_prop", "unknown_scene", "wrong_folder"],
			"не в целых пикселях, тайл не по автокраям, размер не кратен клетке, поле не из каталога, сцена не из каталога, не та папка")
	level.free()


## Равны ли значения (дробные и векторы — с точностью до округления float)
func same(a: Variant, b: Variant) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return is_equal_approx(float(a), float(b))
	if a is Vector2 and b is Vector2:
		return (a as Vector2).is_equal_approx(b)
	return typeof(a) == typeof(b) and a == b
