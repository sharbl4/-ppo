extends SceneTree

## Тест списка «Мои уровни»: отображение черновиков, выбор и действия управления.


const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var levels_dir: String
var screen: Control
var runtime: Node
var original_directory: String


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	levels_dir = user_dir.path("levels")
	runtime = root.get_node("LevelEditorRuntime")
	original_directory = runtime.repository.directory
	runtime.repository.directory = levels_dir
	clean()
	runtime.repository.create_level("Первый", "central")
	runtime.repository.create_level("Второй", "central")
	screen = load("res://ui/menus/my_levels.tscn").instantiate()
	root.add_child(screen)
	current_scene = screen
	await process_frame
	test_list()
	await test_duplicate()
	test_share_import()
	screen.queue_free()
	await process_frame
	clean()
	runtime.repository.directory = original_directory
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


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


func test_list() -> void:
	print("Список пользовательских уровней")
	check(screen.get_node("%LevelList").get_child_count() == 2, "оба уровня показаны карточками")
	check(not screen.get_node("%EmptyState").visible, "пустое состояние скрыто")
	check((screen.get_node("%DetailTitle") as Label).text in ["Первый", "Второй"],
			"выбранный уровень показан справа")
	check(screen.get_node("%Actions").get_child_count() == 6,
			"есть игра, правка, переименование, копия, удаление и обмен кодом")
	check(not (screen.get_node("%Actions").get_child(0) as GameButton).disabled,
			"действия доступны для выбранного уровня")


func test_duplicate() -> void:
	print("Дублирование из списка")
	screen.call("_duplicate_selected")
	await process_frame
	check(runtime.repository.list_levels().size() == 3, "создан третий уровень")
	check(screen.get_node("%LevelList").get_child_count() == 3, "карточка копии появилась")


func test_share_import() -> void:
	print("Экспорт и импорт кода из библиотеки")
	var source: RefCounted = runtime.repository.load_level(screen.get("selected_id"))
	var code: String = runtime.call("encode_share_code", source)
	check(code.begins_with("OMSK1."), "код экспорта сформирован")
	var imported: RefCounted = runtime.call("import_share_code", code)
	check(imported != null and imported.id != source.id, "код импортирован как новый локальный уровень")
	if imported != null:
		check(imported.content_hash() == source.content_hash() and not imported.verified,
				"содержимое сохранено, чужой verify сброшен")
