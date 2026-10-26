extends SceneTree

# Одноразовый генератор levels/level_sandbox.tscn — уровня, унаследованного от шаблона.
# После генерации песочница — обычная сцена, правится в редакторе.
# ВНИМАНИЕ: повторный запуск перезапишет ручные правки песочницы.
# Запуск: timeout 90 <godot> --headless --path . -s tools/make_sandbox.gd
#
# Сохранить сцену унаследованной из скрипта Godot не умеет (PackedScene.pack
# копирует весь шаблон), поэтому .tscn пишется текстом: ссылка на шаблон,
# нарисованная земля и добавленные объекты. Потом сцена пересохраняется так же,
# как это делает редактор (uid, индексы узлов), — тогда открытие и сохранение
# в редакторе ничего в файле не меняют.

const TEMPLATE: String = "res://levels/level_template.tscn"
const OUT: String = "res://levels/level_sandbox.tscn"
const GROUND_TOP: int = 20       # строка верхнего тайла земли (y = 320)
const GROUND_ROWS: int = 3
const PLATFORM_TILES: Array[Vector2i] = [Vector2i(5, 0), Vector2i(6, 0), Vector2i(7, 0)]
const WALL_TILE: Vector2i = Vector2i(4, 0)

# Сцены объектов -> id в файле
var scenes: Dictionary = {}
# Текст узлов объектов
var nodes: String = ""


func _initialize() -> void:
	var level: Node = load(TEMPLATE).instantiate()
	var ground: TileMapLayer = level.get_node("Ground")
	# Участки земли: столбцы от и до (не включая). Между ними — провалы:
	# 8 тайлов (обычный прыжок), 11 тайлов (кофе), 16 тайлов (птица), 2 тайла (люк),
	# 22 тайла (транспорт; дальше, чем достают кофе и птица)
	for part in [Vector2i(0, 30), Vector2i(38, 64), Vector2i(75, 97), Vector2i(113, 142),
			Vector2i(144, 170), Vector2i(192, 220)]:
		var cells: Array[Vector2i] = []
		for x in range(part.x, part.y):
			for y in range(GROUND_TOP, GROUND_TOP + GROUND_ROWS):
				cells.append(Vector2i(x, y))
		ground.set_cells_terrain_connect(cells, 0, 0)
	# Висячая платформа над вторым участком
	for i in 5:
		var tile: Vector2i = PLATFORM_TILES[1]
		if i == 0:
			tile = PLATFORM_TILES[0]
		elif i == 4:
			tile = PLATFORM_TILES[2]
		ground.set_cell(Vector2i(44 + i, 17), 0, tile)
	# Кирпичная стена в конце уровня
	for y in range(GROUND_TOP - 5, GROUND_TOP):
		ground.set_cell(Vector2i(219, y), 0, WALL_TILE)
	var tile_data: String = Marshalls.raw_to_base64(ground.tile_map_data)
	level.free()

	add("Decor", "res://objects/decor/lyubochka_bench.tscn", "LyubochkaBench", Vector2(120, 320), {})
	add("Decor", "res://objects/decor/street_lamp.tscn", "StreetLamp", Vector2(250, 320), {})
	add("Decor", "res://objects/decor/bench.tscn", "Bench", Vector2(440, 320), {})
	add("Decor", "res://objects/decor/trash_bin.tscn", "TrashBin", Vector2(464, 320), {})
	add("Pickups", "res://objects/coffee_shop.tscn", "CoffeeShop", Vector2(664, 320), {})
	add("Pickups", "res://objects/coffee_cup.tscn", "CoffeeCup", Vector2(964, 300), {})
	add("Pickups", "res://objects/omsk_bird.tscn", "OmskBird", Vector2(1528, 298), {})
	var tokens: Array[Vector2] = [Vector2(200, 298), Vector2(544, 260), Vector2(736, 256),
			Vector2(1112, 250), Vector2(1688, 240), Vector2(2042, 298)]
	for i in tokens.size():
		add("Pickups", "res://objects/token.tscn", "Token%d" % (i + 1), tokens[i], {})
	add("Enemies", "res://enemies/pigeon.tscn", "Pigeon1", Vector2(300, 290), {})
	add("Enemies", "res://enemies/crow.tscn", "Crow1", Vector2(864, 236), {"patrol_distance": "60.0"})
	add("Enemies", "res://enemies/magpie.tscn", "Magpie1", Vector2(1378, 220), {"detect_radius": "70.0"})
	add("Enemies", "res://enemies/pigeon.tscn", "Pigeon2", Vector2(1952, 290), {"patrol_distance": "40.0"})
	add("Enemies", "res://enemies/scooter.tscn", "Scooter1", Vector2(1278, 300), {})
	add("Enemies", "res://enemies/tourist.tscn", "Tourist1", Vector2(400, 300), {})
	# Финиш — обычный объект в корне уровня (флаг или Тарские ворота)
	add("Hazards", "res://objects/manhole.tscn", "Manhole1", Vector2(2272, 320), {})
	# ГАЗель (80 px) ездит через весь провал 2720..3072: от края до края
	add("Platforms", "res://objects/gazelle.tscn", "Gazelle1", Vector2(2760, 320),
			{"offset": "Vector2(272, 0)", "travel_time": "2.7"})
	add(".", "res://objects/finish_gates.tscn", "FinishGates", Vector2(3440, 296), {})

	# uid читаем до перезаписи файла, иначе он потеряется
	var uid: int = scene_uid()
	var text: String = "[gd_scene load_steps=%d format=4]\n\n" % (scenes.size() + 2)
	text += "[ext_resource type=\"PackedScene\" path=\"%s\" id=\"1_template\"]\n" % TEMPLATE
	for path in scenes:
		text += "[ext_resource type=\"PackedScene\" path=\"%s\" id=\"%s\"]\n" % [path, scenes[path]]
	text += "\n[node name=\"LevelSandbox\" instance=ExtResource(\"1_template\")]\n"
	text += "\n[node name=\"Ground\" parent=\".\"]\ntile_map_data = PackedByteArray(\"%s\")\n" % tile_data
	text += nodes

	var file: FileAccess = FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	resave_like_editor()
	add_uid(uid)
	print("Сохранено: ", OUT)
	quit()


## uid песочницы: прежний, если файл уже есть, иначе новый
func scene_uid() -> int:
	var id: int = ResourceLoader.get_resource_uid(OUT)
	if id == ResourceUID.INVALID_ID:
		id = ResourceUID.create_id()
	return id


## Загрузить сцену для редактирования и сохранить по тому же пути — как редактор.
## Он сам расставит индексы узлов и уберёт свойства, равные шаблону
func resave_like_editor() -> void:
	var scene: PackedScene = load(OUT)
	var level: Node = scene.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	var packed: PackedScene = PackedScene.new()
	packed.pack(level)
	level.free()
	ResourceSaver.save(packed, OUT)


## Сохранение из скрипта uid не пишет (ResourceSaver.set_uid появился позже 4.4),
## поэтому вписываем его в первую строку сами: [gd_scene ... uid="uid://..."]
func add_uid(uid: int) -> void:
	var text: String = FileAccess.get_file_as_string(OUT)
	var header_end: int = text.find("]")
	text = text.left(header_end) + " uid=\"%s\"" % ResourceUID.id_to_text(uid) + text.substr(header_end)
	var file: FileAccess = FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## Добавить объект в папку уровня (props — значения как в .tscn)
func add(folder: String, scene_path: String, node_name: String, pos: Vector2, props: Dictionary) -> void:
	if not scenes.has(scene_path):
		scenes[scene_path] = "%d_%s" % [scenes.size() + 2, scene_path.get_file().get_basename()]
	nodes += "\n[node name=\"%s\" parent=\"%s\" instance=ExtResource(\"%s\")]\n" % [node_name, folder, scenes[scene_path]]
	nodes += "position = Vector2(%d, %d)\n" % [pos.x, pos.y]
	for key in props:
		nodes += "%s = %s\n" % [key, props[key]]
