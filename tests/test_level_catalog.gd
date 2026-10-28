extends SceneTree

## Тест каталога объектов редактора (core/level_format/level_catalog.gd): каждая строка
## совпадает со своей сценой — сцена и значок есть, папка есть в шаблоне, свойства есть
## у сцены и значения по умолчанию те же, хитбокс помещается в размер, клетка и сдвиг
## переводятся туда и обратно, подсказки покрывают все готовые тексты HintZone. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_level_catalog.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md): классы — через load().

const TEMPLATE: String = "res://levels/template/level_template.tscn"
const ICONS_DIR: String = "res://assets/ui/icons/"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var catalog: GDScript
var metrics: GDScript


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	catalog = load("res://core/level_format/level_catalog.gd")
	metrics = load("res://core/level_format/object_metrics.gd")
	test_entries()
	test_props()
	test_hint_enums()
	test_placement()
	test_values()
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func test_entries() -> void:
	print("Типы: сцена, значок, папка, группа, хитбокс")
	var template: Node = load(TEMPLATE).instantiate()
	var scenes: Dictionary = {}
	for type: String in catalog.TYPES:
		var entry: Dictionary = catalog.TYPES[type]
		check(ResourceLoader.exists(entry["scene"]), "%s: сцена %s есть" % [type, entry["scene"]])
		check(not scenes.has(entry["scene"]), "%s: сцена ни у кого больше" % type)
		scenes[entry["scene"]] = true
		check(catalog.type_for_scene(entry["scene"]) == type, "%s: тип по сцене" % type)
		check(FileAccess.file_exists(ICONS_DIR + entry["icon"] + ".svg"),
				"%s: значок %s есть" % [type, entry["icon"]])
		check(entry["folder"] == "" or template.has_node(entry["folder"]),
				"%s: папка %s есть в шаблоне" % [type, entry["folder"]])
		check(catalog.GROUPS.has(entry["group"]), "%s: группа %s есть" % [type, entry["group"]])
		check(catalog.CATEGORY_TITLES.has(entry["category"]), "%s: раздел палитры есть" % type)
		var size: Vector2 = Vector2(entry["size"][0], entry["size"][1]) * catalog.TILE
		var shape: Vector2 = metrics.shape_size(type)
		check(shape.x <= size.x + catalog.TILE and shape.y <= size.y + catalog.TILE,
				"%s: хитбокс %s помещается в размер %s (± клетка)" % [type, shape, size])
	template.free()
	for category: int in catalog.CATEGORY_TITLES:
		check(not catalog.palette_types(category).is_empty(),
				"в разделе «%s» есть объекты" % catalog.CATEGORY_TITLES[category])
	check(not catalog.palette_types(catalog.Category.HAZARD).has("pit"), "яма — не в палитре")
	check(catalog.prop_spec("token", "tier")["values"].keys() == ["silver", "gold", "diamond"],
			"у жетона есть номинал: серебро, золото, бриллиант")


func test_props() -> void:
	print("Свойства: есть у сцены, значение по умолчанию то же, в своих пределах")
	for type: String in catalog.TYPES:
		var values: Dictionary = metrics.values(type)
		var props: Dictionary = catalog.TYPES[type]["props"]
		for name: String in props:
			var spec: Dictionary = props[name]
			var label: String = "%s.%s" % [type, name]
			check(catalog.type_error(spec, spec["default"]) == "", label + ": вид значения по умолчанию")
			check(catalog.in_range(spec, spec["default"]), label + ": по умолчанию — в пределах")
			check(spec.has("title"), label + ": есть подпись")
			if not spec.get("apply", true):
				check(not values.has(name), label + ": у сцены такого поля ещё нет (apply: false)")
				continue
			check(values.has(name), label + ": поле есть у сцены")
			if not values.has(name):
				continue
			var expected: Variant = catalog.to_scene(spec, spec["default"])
			check(same_value(values[name], expected),
					"%s: в сцене %s, в каталоге %s" % [label, values[name], expected])
			check(catalog.from_scene(spec, values[name]) == spec["default"],
					label + ": из сцены в JSON — то же значение по умолчанию")


func test_hint_enums() -> void:
	print("Подсказки: все готовые тексты и значки HintZone")
	var hint_zone: GDScript = load("res://objects/hints/hint_zone.gd")
	var presets: Dictionary = catalog.prop_spec("hint_zone", "preset")["values"]
	check(presets.size() == hint_zone.Preset.size(), "столько же вариантов, сколько Preset")
	for key: String in hint_zone.Preset:
		check(presets.get(key.to_lower()) == hint_zone.Preset[key], "preset %s" % key.to_lower())
	var icons: Dictionary = catalog.prop_spec("hint_zone", "icon")["values"]
	check(icons.size() == hint_zone.Icon.size(), "столько же значков, сколько Icon")
	for key: String in hint_zone.Icon:
		check(icons.get(key.to_lower()) == hint_zone.Icon[key], "icon %s" % key.to_lower())


func test_placement() -> void:
	print("Клетка и сдвиг: туда и обратно")
	var points: Array[Vector2i] = [Vector2i(0, 0), Vector2i(200, 298), Vector2i(544, 260),
			Vector2i(-37, 5), Vector2i(3440, 296), Vector2i(15, 15), Vector2i(16, 16)]
	for type: String in ["token", "manhole", "finish_gates", "start"]:
		for point: Vector2i in points:
			var placed: Dictionary = catalog.place(type, point)
			var off: Vector2i = placed["off"]
			check(off.x >= 0 and off.x < catalog.TILE and off.y >= 0 and off.y < catalog.TILE,
					"%s %s: сдвиг %s в пределах клетки" % [type, point, off])
			check(Vector2i(catalog.world_position(type, placed["at"], off)) == point,
					"%s %s: обратно та же точка" % [type, point])
	check(catalog.place("manhole", Vector2i(2272, 320)) == {"at": Vector2i(142, 19), "off": Vector2i.ZERO},
			"люк песочницы — ровно в клетке, без сдвига")
	check(catalog.place("hint_zone", Vector2i(0, 320))["at"] == Vector2i(0, 19),
			"подсказка на земле y 320 — в клетке над землёй (ряд 19)")


func test_values() -> void:
	print("Значения: вид, пределы, перевод")
	var speed: Dictionary = catalog.prop_spec("gazelle", "speed_ratio")
	check(catalog.from_scene(speed, 0.6000001) is float and catalog.from_scene(speed, 0.6000001) == 0.6,
			"дробное округляется до шага")
	check(catalog.from_scene(catalog.prop_spec("pigeon", "patrol_distance"), 40.0) is int,
			"целое дробное пишется как int")
	var size: Dictionary = catalog.prop_spec("hint_zone", "size")
	check(catalog.from_scene(size, Vector2(160, 96)) == [10, 6], "размер подсказки — в клетках")
	check(catalog.from_scene(size, Vector2(150, 96)) == null, "не кратный клетке — не переводится")
	check(catalog.to_scene(size, [10.0, 6.0]) == Vector2(160, 96), "клетки → пиксели")
	var width: Dictionary = catalog.prop_spec("manhole", "width_tiles")
	check(catalog.type_error(width, 3.0) == "", "3.0 из JSON — целое")
	check(catalog.type_error(width, 3.5) != "", "3.5 — не целое")
	check(catalog.type_error(width, "3") != "", "текст — не число")
	check(not catalog.in_range(width, 2.0), "люк в 2 клетки — вне пределов")
	var preset: Dictionary = catalog.prop_spec("hint_zone", "preset")
	check(catalog.type_error(preset, "fly") != "", "незнакомый вариант — ошибка вида")
	var text: Dictionary = catalog.prop_spec("hint_zone", "text")
	check(not catalog.in_range(text, "я".repeat(121)), "длинный текст — вне пределов")
	var offset: Dictionary = catalog.prop_spec("gazelle", "offset")
	check(catalog.type_error(offset, [272.0, 0.0]) == "", "путь [272, 0] — пара целых")
	check(catalog.type_error(offset, [272.5, 0.0]) != "", "дробный путь — ошибка вида")
	check(catalog.prop_spec("pigeon", "nope").is_empty() and not catalog.has_type("dragon"),
			"незнакомые свойство и тип — пусто")


## Значения из сцены и из каталога равны (дробные — с точностью до округления float)
func same_value(a: Variant, b: Variant) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return is_equal_approx(float(a), float(b))
	return a == b
