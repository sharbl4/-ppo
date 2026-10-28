class_name LevelSerializer
extends RefCounted

## Обратное к LevelBuilder: нарисованный уровень (.tscn — песочница, наши уровни) → LevelData.
## Тайлы Ground — в виды клеток, герой — в старт, экземпляры сцен из каталога — в объекты
## (тип по пути сцены, свойства — только из каталога и не по умолчанию).
## Уровень может быть не в дереве (check_level, тесты).
##
## Что в JSON не попадёт или попадёт иначе — предупреждение в issues: объект не из
## каталога, тайл нарисован не по автокраям, объект не в своей папке, точка не в целых
## пикселях, изменённое поле, которого нет в каталоге.

const GROUND_NODE: String = "Ground"
const START_NODE: String = "Player"
## Экраны и HUD шаблона — не объекты уровня
const UI_DIR: String = "res://ui/"

## Проблемы последнего перевода
var issues: Array[LevelIssue] = []


## Перевести уровень level в LevelData. level_path — его источник (путь сцены)
func serialize(level: Node, level_path: String) -> LevelData:
	issues.clear()
	var data: LevelData = LevelData.new()
	data.id = level_path.get_file().get_basename()
	var index: int = Levels.find(level_path)
	if index >= 0:
		data.title = Levels.LIST[index]["title"]
	var ground: TileMapLayer = level.get_node_or_null(GROUND_NODE)
	if ground != null:
		_read_tiles(ground, data)
	var player: Node2D = level.get_node_or_null(START_NODE)
	if player != null:
		_read_object(level, player, LevelCatalog.START_TYPE, data)
	for node: Node in _placed_objects(level):
		var type: String = LevelCatalog.type_for_scene(node.scene_file_path)
		if type == "":
			issues.append(LevelIssue.warning(&"unknown_scene",
					"%s (%s) — объекта нет в каталоге редактора, проверка и JSON его не видят"
					% [node.name, node.scene_file_path]))
			continue
		_read_object(level, node, type, data)
	data.sort_objects()
	return data


## Позиция узла в координатах уровня (уровень может быть не в дереве — без global_position)
static func level_position(level: Node, node: Node) -> Vector2:
	var pos: Vector2 = Vector2.ZERO
	var current: Node = node
	while current != null and current != level:
		if current is Node2D:
			pos += (current as Node2D).position
		current = current.get_parent()
	return pos


## Тайлы Ground → виды клеток (с учётом сдвига Ground)
func _read_tiles(ground: TileMapLayer, data: LevelData) -> void:
	var tile: Vector2 = Vector2(LevelCatalog.TILE, LevelCatalog.TILE)
	var shift: Vector2 = ground.position / tile
	if shift != shift.round():
		issues.append(LevelIssue.warning(&"ground_offset",
				"Ground сдвинут на %s — не кратно клетке, тайлы встанут по сетке" % ground.position))
	var offset: Vector2i = Vector2i(shift.round())
	var cells: Dictionary = {}
	var atlas_of: Dictionary = {}
	for cell: Vector2i in ground.get_used_cells():
		var atlas: Vector2i = ground.get_cell_atlas_coords(cell)
		var kind: int = LevelTiles.kind_of(atlas)
		if ground.get_cell_source_id(cell) != LevelTiles.SOURCE_ID or kind < 0:
			issues.append(LevelIssue.warning(&"unknown_tile",
					"Тайл в клетке (%d, %d) не из атласа уровня — считаю его землёй"
					% [cell.x, cell.y], cell + offset))
			kind = LevelTiles.Kind.GROUND
		cells[cell + offset] = kind
		atlas_of[cell + offset] = atlas if ground.get_cell_alternative_tile(cell) == 0 else -Vector2i.ONE
	data.set_cells(cells)
	_check_autotile(cells, atlas_of)


## Тайлы, нарисованные не по автокраям, после сборки из JSON станут другими: одно
## предупреждение со счётом и первой такой клеткой
func _check_autotile(cells: Dictionary, atlas_of: Dictionary) -> void:
	var count: int = 0
	var first: Vector2i = Vector2i.ZERO
	for cell: Vector2i in cells:
		if LevelTiles.autotile(cells, cell) != atlas_of[cell]:
			if count == 0 or cell.x < first.x or (cell.x == first.x and cell.y < first.y):
				first = cell
			count += 1
	if count > 0:
		issues.append(LevelIssue.warning(&"hand_tile",
				"Тайлов не по автокраям: %d (первый — клетка %d, %d). Из JSON они соберутся по автокраям"
				% [count, first.x, first.y], first))


func _read_object(level: Node, node: Node, type: String, data: LevelData) -> void:
	var entry: Dictionary = LevelCatalog.get_entry(type)
	var pos: Vector2 = level_position(level, node)
	if pos != pos.round():
		issues.append(LevelIssue.warning(&"fractional_position",
				"%s (%s): точка не в целых пикселях — округлю" % [node.name, pos]))
	var placed: Dictionary = LevelCatalog.place(type, Vector2i(pos.round()))
	if type != LevelCatalog.START_TYPE:
		_check_folder(level, node, entry)
	var props: Dictionary = {}
	for name: String in entry["props"]:
		var spec: Dictionary = entry["props"][name]
		var value: Variant = _json_value(node, name, spec)
		if value != spec["default"]:
			props[name] = value
	_check_lost_values(node, type)
	data.add_object(type, placed["at"], placed["off"], props)


## Значение свойства как в JSON. Точно не переводится — предупреждение и значение по умолчанию
func _json_value(node: Node, name: String, spec: Dictionary) -> Variant:
	if not spec.get("apply", true):
		return node.get_meta(name, spec["default"])
	var value: Variant = LevelCatalog.from_scene(spec, node.get(name))
	if value == null:
		issues.append(LevelIssue.warning(&"inexact_prop",
				"%s: «%s» = %s не переводится в JSON точно — будет по умолчанию"
				% [node.name, spec["title"], node.get(name)]))
		return spec["default"]
	return value


## Объект лежит в папке своего типа (декор — в Decor: она рисуется за героем)
func _check_folder(level: Node, node: Node, entry: Dictionary) -> void:
	var folder: String = entry["folder"]
	var expected: Node = level if folder == "" else level.get_node_or_null(folder)
	if node.get_parent() == expected:
		return
	var where: String = "в корень уровня" if folder == "" else "в папку " + folder
	issues.append(LevelIssue.warning(&"wrong_folder",
			"%s — %s: положи его %s" % [node.name, entry["title"], where]))


## Поля сцены, изменённые у этого объекта, но которых нет в каталоге, в JSON не попадут
func _check_lost_values(node: Node, type: String) -> void:
	var fresh: Dictionary = ObjectMetrics.values(type)
	var current: Dictionary = ObjectMetrics.script_values(node)
	var props: Dictionary = LevelCatalog.get_entry(type)["props"]
	for name: String in current:
		if props.has(name) or not fresh.has(name):
			continue
		if not _same(current[name], fresh[name]):
			issues.append(LevelIssue.warning(&"lost_prop",
					"%s: поле %s изменено (%s), а в каталоге редактора его нет — в JSON не попадёт"
					% [node.name, name, current[name]]))


## Экземпляры сцен на уровне (без их внутренних узлов), кроме героя и интерфейса
func _placed_objects(level: Node) -> Array[Node]:
	var result: Array[Node] = []
	var stack: Array[Node] = [level]
	while not stack.is_empty():
		var parent: Node = stack.pop_back()
		for child: Node in parent.get_children():
			if child.name == START_NODE and parent == level:
				continue
			if child.scene_file_path == "":
				stack.append(child)
			elif not child.scene_file_path.begins_with(UI_DIR):
				result.append(child)
	result.reverse()
	return result


## Равны ли значения (дробные — с точностью до округления float)
static func _same(a: Variant, b: Variant) -> bool:
	if a is float and b is float:
		return is_equal_approx(a, b)
	if typeof(a) != typeof(b):
		return false
	return a == b
