extends RefCounted

## Временная папка теста в user://. Основная папка проекта и её копии (git worktree)
## делят один user://, поэтому каждый запуск теста пишет только в свою подпапку
## user://test_runs/<тест>_<pid>/ и удаляет её в конце.
## SaveStore и библиотека уровней редактора тоже смотрят сюда: даже косвенная запись
## (Progress, Settings, автосохранение редактора) не трогает настоящие save.json и levels.
## Папки упавших и зависших тестов убирает следующий запуск — по времени старта (файл
## STARTED_FILE), а не по pid: OS.is_process_running видит только процессы, которые
## Godot запустил сам, и чужой живой тест для него «не запущен».
## Как пользоваться (в run(), когда автозагрузки уже в дереве):
##   user_dir = USER_DIR_SCRIPT.new(self)
##   var file: String = user_dir.path("save.json")
##   user_dir.cleanup()   # перед quit()

const ROOT: String = "user://test_runs"
## Сохранение теста: сюда сразу смотрит SaveStore
const SAVE_FILE: String = "save.json"
## Библиотека уровней теста: сюда сразу смотрит LevelEditorRuntime
const LEVELS_DIR: String = "levels"
## Время старта теста (секунды Unix) — по нему видно, что папка брошена
const STARTED_FILE: String = "started"
## Папка старше этого (секунд) — от упавшего или зависшего теста: живой столько не идёт
const STALE_SECONDS: int = 3600

var directory: String


func _init(tree: SceneTree) -> void:
	_remove_stale()
	var test_name: String = (tree.get_script() as Script).resource_path.get_file().get_basename()
	directory = ROOT.path_join("%s_%d" % [test_name, OS.get_process_id()])
	_remove_tree(directory)
	DirAccess.make_dir_recursive_absolute(directory)
	write_started(directory, int(Time.get_unix_time_from_system()))
	_redirect(tree)


## Записать время старта в папку теста (тест уборки подделывает так старую папку)
static func write_started(folder: String, unix_time: int) -> void:
	var file: FileAccess = FileAccess.open(folder.path_join(STARTED_FILE), FileAccess.WRITE)
	if file != null:
		file.store_string(str(unix_time))


## Путь к файлу или папке внутри папки теста
func path(file_name: String) -> String:
	return directory.path_join(file_name)


## Удалить папку теста со всем содержимым. Общую папку не трогаем: в неё в этот же
## момент может создавать свою папку другой тест
func cleanup() -> void:
	_remove_tree(directory)


func _redirect(tree: SceneTree) -> void:
	tree.root.get_node("UiRouter").allow_level_fixtures = true
	var save_store: Node = tree.root.get_node("SaveStore")
	save_store.save_path = path(SAVE_FILE)
	save_store.reload()
	var runtime: Node = tree.root.get_node("LevelEditorRuntime")
	runtime.repository.directory = path(LEVELS_DIR)


# Папки тестов, которые упали или зависли (старше STALE_SECONDS), — убрать
func _remove_stale() -> void:
	if not DirAccess.dir_exists_absolute(ROOT):
		return
	var now: int = int(Time.get_unix_time_from_system())
	for folder: String in DirAccess.get_directories_at(ROOT):
		if now - _started_time(ROOT.path_join(folder)) > STALE_SECONDS:
			_remove_tree(ROOT.path_join(folder))


# Время старта теста: из STARTED_FILE, а если его нет (папку только что создали или она
# старого вида) — время изменения самой папки
func _started_time(folder: String) -> int:
	var marker: String = folder.path_join(STARTED_FILE)
	if FileAccess.file_exists(marker):
		var started: String = FileAccess.get_file_as_string(marker)
		if started.is_valid_int():
			return started.to_int()
	return FileAccess.get_modified_time(folder)


func _remove_tree(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	for child: String in DirAccess.get_directories_at(folder):
		_remove_tree(folder.path_join(child))
	DirAccess.remove_absolute(folder)
