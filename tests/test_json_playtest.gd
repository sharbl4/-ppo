extends SceneTree

## JSON-уровень идёт через UiRouter и runtime-хост; плейтест «отсюда» возвращается
## в редактор и ставит отметку только для успешно пройденного неизменённого уровня.

const RUNTIME_SCENE: String = "res://levels/template/level_runtime.tscn"
const SPAWN: Vector2 = Vector2(320, 304)
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var levels_dir: String
var runtime: Node
var router: Node
var repository: RefCounted
var previous_repository: RefCounted
var previous_router_instant: bool


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	levels_dir = user_dir.path("levels")
	runtime = root.get_node("LevelEditorRuntime")
	router = root.get_node("UiRouter")
	previous_repository = runtime.get("repository")
	previous_router_instant = router.get("instant")
	router.set("instant", true)
	repository = load("res://core/level_format/level_repository.gd").new()
	repository.directory = levels_dir
	runtime.set("repository", repository)
	clean()
	var data: RefCounted = _make_level()
	check(repository.save_level(data), "валидный JSON записан")
	check(runtime.call("open_level", data.id), "уровень открыт редактором")
	await test_routed_playtest(data.id)
	if current_scene != null:
		var last_scene: Node = current_scene
		current_scene = null
		last_scene.queue_free()
		await process_frame
	clean()
	runtime.set("session", null)
	runtime.set("repository", previous_repository)
	router.set("instant", previous_router_instant)
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func frames_until(predicate: Callable) -> void:
	for i: int in 120:
		if predicate.call():
			return
		await process_frame


func _make_level() -> RefCounted:
	var data: RefCounted = load("res://core/level_format/level_data.gd").new()
	data.id = "router_test"
	data.title = "Тест маршрута"
	data.author = "Тест"
	data.district = "central"
	var tiles: GDScript = load("res://core/level_format/level_tiles.gd")
	var cells: Dictionary = {}
	for x: int in 80:
		cells[Vector2i(x, 20)] = tiles.Kind.GROUND
		cells[Vector2i(x, 21)] = tiles.Kind.GROUND
	data.set_cells(cells)
	data.add_object("start", Vector2i(2, 19))
	data.add_object("finish_flag", Vector2i(75, 19))
	return data


func test_routed_playtest(level_id: String) -> void:
	print("Плейтест JSON через UiRouter")
	var source_path: String = runtime.get("current_path")
	check(FileAccess.file_exists(source_path), "путь сессии указывает на JSON-файл")
	check(repository.load_level(level_id) != null, "JSON после открытия доступен библиотеке")
	check(runtime.call("prepare_runtime", source_path), "роутер может подготовить JSON к сборке")
	check(runtime.call("start_playtest", true, SPAWN, "res://tests/fixtures/route_return.tscn"),
			"плейтест принят роутером")
	await frames_until(func() -> bool: return current_scene != null and current_scene.name == "RuntimeLevel")
	var host: Node = current_scene
	if host == null or host.name != "RuntimeLevel":
		check(false, "UiRouter переключил сцену на runtime-хост")
		return
	check(host != null and host.scene_file_path == RUNTIME_SCENE, "переключена сцена runtime-хоста")
	check(host != null and host.get("level_path") == repository.path_for(level_id),
			"источник JSON хранится отдельно от scene_file_path")
	var level: Node = host.get_node_or_null("Level") if host != null else null
	check(level != null and level.get("level_path") == repository.path_for(level_id),
			"собранный уровень сохранил level_path")
	if level == null:
		return
	var player: Node2D = level.get_node("Player")
	check(player.get("start_position").is_equal_approx(SPAWN), "стартовая точка переопределена для плейтеста")
	runtime.call("cancel_playtest")
	await frames_until(func() -> bool: return current_scene != null \
			and current_scene.scene_file_path == "res://tests/fixtures/route_return.tscn")
	var canceled: RefCounted = repository.load_level(level_id)
	check(canceled != null and not canceled.verified, "выход без финиша не ставит отметку")
	check(not runtime.get("is_playtest"), "отмена плейтеста сбрасывает режим")
	check(runtime.call("start_playtest", true, SPAWN, "res://tests/fixtures/route_return.tscn"),
			"повторный плейтест запускается")
	await frames_until(func() -> bool: return current_scene != null and current_scene.name == "RuntimeLevel")
	var second_host: Node = current_scene
	var second_level: Node = second_host.get_node("Level")
	var second_player: Node2D = second_level.get_node("Player")
	second_level.get_node("FinishFlag1").call("_on_body_entered", second_player)
	await frames_until(func() -> bool: return current_scene != null \
			and current_scene.scene_file_path == "res://tests/fixtures/route_return.tscn")
	var saved: RefCounted = repository.load_level(level_id)
	check(saved != null and saved.verified, "успешное завершение пометило уровень пройденным")
	check(not runtime.get("is_playtest"), "после завершения режим плейтеста сброшен")


func clean() -> void:
	var dir: DirAccess = DirAccess.open(levels_dir)
	if dir == null:
		return
	dir.list_dir_begin()
	var filename: String = dir.get_next()
	while filename != "":
		if not dir.current_is_dir():
			DirAccess.remove_absolute(ProjectSettings.globalize_path(levels_dir.path_join(filename)))
		filename = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(levels_dir))
