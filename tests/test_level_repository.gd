extends SceneTree

## Тест локальной библиотеки уровней: доступ к локациям, CRUD, атомарный JSON и защита id.
## Запуск — через tests/run_all.ps1 (таймаут обязателен для тестов Godot).


const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var levels_dir: String
var repository: RefCounted


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	levels_dir = user_dir.path("levels")
	repository = load("res://core/level_format/level_repository.gd").new()
	repository.directory = levels_dir
	clean()
	test_district_access()
	test_crud()
	test_bad_ids()
	clean()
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


func test_district_access() -> void:
	print("Локации редактора")
	check(repository.can_use_district("central"), "Центральный доступен бесплатно")
	check(not repository.can_use_district("soviet"), "некупленный Советский недоступен")
	check(not repository.can_use_district("student"), "скин не считается локацией")
	var progress: Node = root.get_node("Progress")
	var purchases: Dictionary = progress.purchases.duplicate(true)
	progress.purchases["soviet"] = true
	check(repository.can_use_district("soviet"), "купленный Советский доступен редактору")
	progress.purchases = purchases


func test_crud() -> void:
	print("Создание, сохранение, переименование, копирование и удаление")
	var data: RefCounted = repository.create_level("  Проба  ", "central")
	check(data != null, "создан пустой черновик")
	if data == null:
		return
	check(data.title == "Проба" and data.district == "central", "метаданные нормализованы")
	check(repository.path_for(data.id).begins_with(levels_dir + "/"), "файл внутри папки библиотеки")
	check(FileAccess.file_exists(repository.path_for(data.id)), "черновик записан на диск")
	var loaded: RefCounted = repository.load_level(data.id)
	check(loaded != null and loaded.to_json() == data.to_json(), "JSON читается без потери данных")
	check(repository.list_levels().size() == 1, "уровень появился в списке")
	check(repository.rename_level(data.id, "Новое название"), "переименование прошло")
	check(repository.load_level(data.id).title == "Новое название", "новое название сохранено")
	var copy: RefCounted = repository.duplicate_level(data.id)
	check(copy != null and copy.id != data.id, "копия получила новый id")
	if copy != null:
		check(not copy.verified, "у копии нет отметки прохождения")
	check(repository.list_levels().size() == 2, "список содержит оригинал и копию")
	check(repository.delete_level(data.id), "оригинал удалён")
	check(repository.load_level(data.id) == null, "удалённый уровень больше не читается")
	if copy != null:
		check(repository.delete_level(copy.id), "копия удалена")
	check(repository.list_levels().is_empty(), "после удаления список пуст")


func test_bad_ids() -> void:
	print("Безопасность идентификатора")
	check(repository.path_for("../escape") == "", "путь с обходом папки запрещён")
	check(repository.load_level("bad/id") == null, "id с разделителем не загружается")
	check(not repository.delete_level(".."), "id точки не удаляется")
