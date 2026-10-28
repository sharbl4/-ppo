extends SceneTree

## Тест сборки уровня из JSON (core/level_format/level_builder.gd): тайлы по автокраям,
## объекты в своих папках со свойствами, старт переносит героя, незнакомые тип и свойство,
## значение не того вида — понятная ошибка без падения; источник уровня (level_path)
## — путь JSON, а не путь сцены: собранный уровень играется, финиш пишет рекорд по нему.
## Время сборки уровня ~700 тайлов печатается; дольше бюджета — предупреждение, не провал.
## Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_level_builder.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## class_name проекта здесь не используем (см. CLAUDE.md): классы — через load().
## Сохранение пишется в отдельный файл, настоящее не трогаем.

const TEMPLATE: String = "res://levels/template/level_template.tscn"
## Бюджет сборки уровня ~700 тайлов на ПК, мс (на телефоне в несколько раз дольше)
const BUILD_BUDGET_MS: float = 50.0
## Сколько раз собрать для замера (берём лучшее: первый раз ещё грузятся сцены)
const BUILD_RUNS: int = 5
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var save_file: String
var json_level_path: String
var data_script: GDScript
var builder_script: GDScript
var tiles: GDScript
var catalog: GDScript
var game_state: Node
var progress: Node


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	save_file = user_dir.path("save.json")
	json_level_path = user_dir.path("levels/test_builder.json")
	data_script = load("res://core/level_format/level_data.gd")
	builder_script = load("res://core/level_format/level_builder.gd")
	tiles = load("res://core/level_format/level_tiles.gd")
	catalog = load("res://core/level_format/level_catalog.gd")
	game_state = root.get_node("GameState")
	progress = root.get_node("Progress")
	root.get_node("UiRouter").instant = true
	var save_store: Node = root.get_node("SaveStore")
	save_store.save_path = save_file
	DirAccess.remove_absolute(save_file)
	save_store.reload()

	test_build()
	test_problems()
	await test_play()
	test_speed()

	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


## Ровная дорога шириной width клеток (2 ряда), провал под люком, старт, финиш и объекты
func sample(width: int = 60) -> RefCounted:
	var data: RefCounted = data_script.new()
	var cells: Dictionary = {}
	for x: int in width:
		if x < 20 or x > 23:
			cells[Vector2i(x, 20)] = tiles.Kind.GROUND
			cells[Vector2i(x, 21)] = tiles.Kind.GROUND
	for x: int in range(30, 33):
		cells[Vector2i(x, 16)] = tiles.Kind.PLATFORM
	data.set_cells(cells)
	data.add_object("start", Vector2i(2, 19))
	data.add_object("finish_flag", Vector2i(width - 3, 19))
	data.add_object("token", Vector2i(8, 18), Vector2i.ZERO, {"tier": "gold"})
	data.add_object("pigeon", Vector2i(12, 19), Vector2i.ZERO, {"patrol_distance": 32})
	data.add_object("manhole", Vector2i(20, 19))
	data.add_object("street_lamp", Vector2i(5, 19))
	data.add_object("hint_zone", Vector2i(0, 19), Vector2i.ZERO, {"preset": "run", "size": [10, 6]})
	return data


func build(data: RefCounted) -> Array:
	var builder: RefCounted = builder_script.new()
	var level: Node2D = builder.build(data, json_level_path)
	return [level, builder.issues]


func codes(issues: Array) -> Array[StringName]:
	var result: Array[StringName] = []
	for issue: RefCounted in issues:
		result.append(issue.code)
	return result


func test_build() -> void:
	print("Сборка")
	var data: RefCounted = sample()
	var built: Array = build(data)
	var level: Node2D = built[0]
	check((built[1] as Array).is_empty(), "без замечаний")
	var ground: TileMapLayer = level.get_node("Ground")
	var cells: Dictionary = data.used_cells()
	check(ground.get_used_cells().size() == cells.size(), "все тайлы на месте: %d" % cells.size())
	var autotiled: bool = true
	for cell: Vector2i in cells:
		autotiled = autotiled and ground.get_cell_atlas_coords(cell) == tiles.autotile(cells, cell)
	check(autotiled, "клетки атласа — по автокраям")
	check(ground.get_cell_atlas_coords(Vector2i(19, 20)) == Vector2i(2, 0), "край провала — правый верхний угол")
	check(ground.get_cell_atlas_coords(Vector2i(31, 16)) == tiles.PLATFORM_MIDDLE, "платформа")
	var player: Node2D = level.get_node("Player")
	check(player.position == catalog.world_position("start", Vector2i(2, 19)), "старт перенёс героя")
	var token: Node2D = level.get_node("Pickups/Token1")
	check(token != null and token.get_meta("tier") == "gold", "жетон в Pickups, номинал — в meta")
	var pigeon: Node2D = level.get_node("Enemies/Pigeon1")
	check(pigeon.get("patrol_distance") == 32.0, "голубь: свойство из JSON")
	check(level.get_node("Hazards/Manhole1").get("width_tiles") == 4, "люк: по умолчанию 4 клетки")
	check(level.get_node("Decor/StreetLamp1") != null, "декор в Decor")
	var hint: Node2D = level.get_node("Hints/HintZone1")
	check(hint.get("size") == Vector2(160, 96) and hint.get("preset") == 0, "подсказка: размер в пикселях, preset RUN")
	var finish: Node2D = level.get_node("FinishFlag1")
	check(finish != null and finish.get_index() < player.get_index(), "финиш в корне, рисуется за героем")
	check(finish.position == Vector2((data.size.x - 3) * 16 + 8, 20 * 16 - 24), "финиш — на 24 px над землёй")
	check(level.get("level_path") == json_level_path, "источник уровня — путь JSON")
	check(level.scene_file_path == TEMPLATE, "путь сцены не подменён")
	level.free()


func test_problems() -> void:
	print("Незнакомое — ошибка, а не падение")
	var data: RefCounted = sample()
	data.add_object("dragon", Vector2i(4, 19))
	data.objects_of("token")[0]["props"]["color"] = "red"
	data.objects_of("manhole")[0]["props"]["width_tiles"] = "широкий"
	var built: Array = build(data)
	var level: Node2D = built[0]
	check(level != null, "уровень всё равно собран")
	var found: Array[String] = []
	for code: StringName in codes(built[1]):
		found.append(String(code))
	found.sort()
	check(found == ["bad_prop_value", "unknown_prop", "unknown_type"], "ошибки: %s" % [found])
	for issue: RefCounted in built[1]:
		print("    ", issue.describe())
		if issue.code == &"unknown_type":
			check(issue.cell == Vector2i(4, 19), "у ошибки есть клетка")
	check(level.get_node("Hazards/Manhole1").get("width_tiles") == 4, "плохое значение пропущено")
	level.free()


func test_play() -> void:
	print("Собранный уровень играется")
	var level: Node2D = build(sample())[0]
	root.add_child(level)
	current_scene = level
	await frames(40)
	check(game_state.current_level_path == json_level_path, "GameState знает источник уровня")
	var player: CharacterBody2D = level.get_node("Player")
	check(player.is_on_floor(), "герой стоит на собранной земле")
	var shape: RectangleShape2D = level.get_node("Hints/HintZone1/CollisionShape2D").shape
	check(shape.size == Vector2(160, 96), "зона подсказки взяла размер")
	game_state.reset_game()
	game_state.start_timer()
	level.get_node("FinishFlag1").call("_on_body_entered", player)
	check(not progress.get_record(json_level_path).is_empty(), "финиш записал рекорд по пути JSON")
	check(game_state.last_level_path == json_level_path, "итоги уровня — по пути JSON")
	# Ждём экран итогов: выйти посреди смены сцены — утечка при выходе
	for i in 60:
		await physics_frame
		if current_scene != null and current_scene.name == "LevelComplete":
			break
	check(current_scene.name == "LevelComplete", "дальше — экран итогов")
	# Экран итогов показывает строки по очереди: даём ему доиграть до выхода из теста
	await frames(60)


func test_speed() -> void:
	print("Время сборки")
	var data: RefCounted = sample(350)
	var tile_count: int = data.used_cells().size()
	var best: float = INF
	for i in BUILD_RUNS:
		var start: int = Time.get_ticks_usec()
		var level: Node2D = build(data)[0]
		best = minf(best, (Time.get_ticks_usec() - start) / 1000.0)
		level.free()
	print("  уровень %d тайлов, %d объектов: сборка %.1f мс (бюджет %.0f мс на ПК)"
			% [tile_count, data.all_objects().size(), best, BUILD_BUDGET_MS])
	if best > BUILD_BUDGET_MS:
		print("  ПРЕДУПРЕЖДЕНИЕ: сборка дольше бюджета — на телефоне будет заметно")
