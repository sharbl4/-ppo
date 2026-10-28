class_name LevelBuilder
extends RefCounted

## Собирает играбельный уровень из шаблона (levels/template) и LevelData: тайлы —
## в Ground (автокрая — LevelTiles), объекты — в свои папки (LevelCatalog), старт —
## переносит героя шаблона. Уровень ещё не в дереве: его ставит на сцену UiRouter.
##
## Незнакомый тип или свойство, значение не того вида — объект или свойство
## пропускается, а в issues — понятная ошибка; сборка не падает. Пределы свойств
## и правила уровней проверяет LevelValidator.
##
##   var builder: LevelBuilder = LevelBuilder.new()
##   var level: Node2D = builder.build(data, "user://levels/abc.json")
##   if LevelIssue.has_errors(builder.issues): …

const TEMPLATE_PATH: String = "res://levels/template/level_template.tscn"
const GROUND_NODE: String = "Ground"
## Герой шаблона — это старт уровня
const START_NODE: String = "Player"

## Проблемы последней сборки
var issues: Array[LevelIssue] = []

# Сцены объектов: путь → PackedScene (загружаем каждую один раз)
var _scenes: Dictionary = {}


## Собрать уровень из data. level_path — источник уровня (путь JSON-файла):
## по нему пишется рекорд и работает «Заново»
func build(data: LevelData, level_path: String) -> Node2D:
	issues.clear()
	var level: Node2D = _load_scene(TEMPLATE_PATH).instantiate()
	level.set("level_path", level_path)
	_build_tiles(level.get_node(GROUND_NODE), data)
	var counts: Dictionary = {}
	for item: Dictionary in data.all_objects():
		_build_object(level, item, counts)
	return level


## Тайлы: вид клетки → клетка атласа по соседям
func _build_tiles(ground: TileMapLayer, data: LevelData) -> void:
	var cells: Dictionary = data.used_cells()
	for cell: Vector2i in cells:
		ground.set_cell(cell, LevelTiles.SOURCE_ID, LevelTiles.autotile(cells, cell))


## Объект в свою папку (старт — перенос героя). counts — сколько уже есть каждого типа (для имён)
func _build_object(level: Node2D, item: Dictionary, counts: Dictionary) -> void:
	var type: String = item["type"]
	var at: Vector2i = item["at"]
	var entry: Dictionary = LevelCatalog.get_entry(type)
	if entry.is_empty():
		issues.append(LevelIssue.error(&"unknown_type",
				"Неизвестный объект «%s» в клетке (%d, %d) — пропущен" % [type, at.x, at.y], at))
		return
	var position: Vector2 = LevelCatalog.world_position(type, at, item["off"])
	if type == LevelCatalog.START_TYPE:
		(level.get_node(START_NODE) as Node2D).position = position
		return
	var node: Node2D = _load_scene(entry["scene"]).instantiate()
	counts[type] = counts.get(type, 0) + 1
	node.name = type.to_pascal_case() + str(counts[type])
	node.position = position
	var props: Dictionary = item["props"]
	for name: String in props:
		_apply_prop(node, type, name, props[name], at)
	if entry["folder"] == "":
		# Финиш — в корне уровня, рисуется за героем
		level.add_child(node)
		level.move_child(node, level.get_node(START_NODE).get_index())
	else:
		level.get_node(entry["folder"]).add_child(node)


## Поставить свойство узлу (apply: false — в meta узла: у сцены его пока нет)
func _apply_prop(node: Node, type: String, name: String, value: Variant, at: Vector2i) -> void:
	var entry: Dictionary = LevelCatalog.get_entry(type)
	var spec: Dictionary = LevelCatalog.prop_spec(type, name)
	if spec.is_empty():
		issues.append(LevelIssue.error(&"unknown_prop",
				"%s: неизвестное свойство «%s» — пропущено" % [entry["title"], name], at))
		return
	var problem: String = LevelCatalog.type_error(spec, value)
	if problem != "":
		issues.append(LevelIssue.error(&"bad_prop_value",
				"%s: свойство «%s» — %s" % [entry["title"], spec["title"], problem], at))
		return
	if spec.get("apply", true):
		node.set(name, LevelCatalog.to_scene(spec, value))
	else:
		node.set_meta(name, value)


func _load_scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]
