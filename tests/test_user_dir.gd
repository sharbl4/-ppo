extends SceneTree

## Тест изоляции тестов в user://: каждый тест пишет только в свою временную папку
## (tests/support/test_user_dir.gd) и убирает её. Основная папка проекта и worktree
## делят один user://, поэтому общие файлы тестам трогать нельзя. Запуск:
##   timeout 90 <godot> --headless --path . -s tests/test_user_dir.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")
const TESTS_DIR: String = "res://tests"
# Строка пути в user:// прямо в тесте — значит, тест пишет мимо своей папки
const USER_LITERAL: String = "\"user:" + "//"
# Номер чужого процесса: для этого Godot он «не запущен», как и любой другой живой тест
const OTHER_PID: int = 2147480000

var failed: int = 0
var user_dir: RefCounted


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	test_every_test_isolated()
	test_redirect()
	test_stale_folders()
	test_cleanup()
	print("Итого провалов: ", failed)
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func test_every_test_isolated() -> void:
	print("Каждый тест пишет только в свою папку")
	for file: String in DirAccess.get_files_at(TESTS_DIR):
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var text: String = FileAccess.get_file_as_string(TESTS_DIR.path_join(file))
		check(text.contains("USER_DIR_SCRIPT.new(self)") and text.contains("user_dir.cleanup()"),
				"%s: своя папка в user:// и уборка" % file)
		check(not text.contains(USER_LITERAL), "%s: путей в user:// мимо своей папки нет" % file)


func test_redirect() -> void:
	print("Сохранение и библиотека уровней — в папке теста")
	var directory: String = user_dir.get("directory")
	check(directory.begins_with(USER_DIR_SCRIPT.ROOT + "/") and directory.ends_with(
			"_%d" % OS.get_process_id()), "папка теста — с номером процесса: " + directory)
	var save_store: Node = root.get_node("SaveStore")
	check(save_store.save_path == user_dir.path("save.json"), "SaveStore пишет в папку теста")
	var repository: RefCounted = root.get_node("LevelEditorRuntime").get("repository")
	check(repository.get("directory") == user_dir.path("levels"), "библиотека уровней — в папке теста")
	root.get_node("Progress").mark_done(&"jump")
	check(FileAccess.file_exists(user_dir.path("save.json")), "косвенная запись (Progress) — в папку теста")


func test_stale_folders() -> void:
	print("Папки упавших тестов убираются, чужие живые — нет")
	var root_dir: String = USER_DIR_SCRIPT.ROOT
	var now: int = int(Time.get_unix_time_from_system())
	var dead: String = root_dir.path_join("test_ghost_%d" % OTHER_PID)
	DirAccess.make_dir_recursive_absolute(dead.path_join("levels"))
	USER_DIR_SCRIPT.write_started(dead, now - USER_DIR_SCRIPT.STALE_SECONDS - 60)
	# Живой тест в другом процессе: OS.is_process_running его pid не видит — папку не трогать
	var alive: String = root_dir.path_join("test_other_%d" % (OTHER_PID + 1))
	DirAccess.make_dir_recursive_absolute(alive)
	USER_DIR_SCRIPT.write_started(alive, now)
	# Другой тест только что создал папку и ещё не записал время старта
	var fresh: String = root_dir.path_join("test_fresh_%d" % (OTHER_PID + 2))
	DirAccess.make_dir_recursive_absolute(fresh)
	var second: RefCounted = USER_DIR_SCRIPT.new(self)
	check(not DirAccess.dir_exists_absolute(dead), "папка старше %d с удалена" % USER_DIR_SCRIPT.STALE_SECONDS)
	check(DirAccess.dir_exists_absolute(alive), "свежая папка чужого процесса на месте")
	check(DirAccess.dir_exists_absolute(fresh), "только что созданная папка без времени старта на месте")
	for folder: String in [alive, fresh]:
		DirAccess.remove_absolute(folder.path_join(USER_DIR_SCRIPT.STARTED_FILE))
		DirAccess.remove_absolute(folder)
	second.call("cleanup")


func test_cleanup() -> void:
	print("Уборка удаляет папку теста целиком")
	user_dir = USER_DIR_SCRIPT.new(self)
	var nested: String = user_dir.path("levels/deep")
	DirAccess.make_dir_recursive_absolute(nested)
	FileAccess.open(nested.path_join("level.json"), FileAccess.WRITE).store_string("{}")
	root.get_node("SaveStore").save()
	user_dir.cleanup()
	check(not DirAccess.dir_exists_absolute(user_dir.get("directory")), "папки теста больше нет")
