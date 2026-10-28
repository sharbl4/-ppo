extends RefCounted

## Временная папка теста в user://. Основная папка проекта и её копии (git worktree)
## делят один user://, поэтому каждый запуск теста пишет только в свою подпапку
## user://test_runs/<тест>_<pid>/ и удаляет её в конце.
## SaveStore и библиотека уровней редактора тоже смотрят сюда: даже косвенная запись
## (Progress, Settings, автосохранение редактора) не трогает настоящие save.json и levels.
## Как пользоваться (в run(), когда автозагрузки уже в дереве):
##   user_dir = USER_DIR_SCRIPT.new(self)
##   var file: String = user_dir.path("save.json")
##   user_dir.cleanup()   # перед quit()

const ROOT: String = "user://test_runs"
## Сохранение теста: сюда сразу смотрит SaveStore
const SAVE_FILE: String = "save.json"
## Библиотека уровней теста: сюда сразу смотрит LevelEditorRuntime
const LEVELS_DIR: String = "levels"

var directory: String


func _init(tree: SceneTree) -> void:
	_remove_stale()
	var test_name: String = (tree.get_script() as Script).resource_path.get_file().get_basename()
	directory = ROOT.path_join("%s_%d" % [test_name, OS.get_process_id()])
	_remove_tree(directory)
	DirAccess.make_dir_recursive_absolute(directory)
	_redirect(tree)


## Путь к файлу или папке внутри папки теста
func path(file_name: String) -> String:
	return directory.path_join(file_name)


## Удалить папку теста со всем содержимым (и общую, если она опустела)
func cleanup() -> void:
	_remove_tree(directory)
	DirAccess.remove_absolute(ROOT)


func _redirect(tree: SceneTree) -> void:
	var save_store: Node = tree.root.get_node("SaveStore")
	save_store.save_path = path(SAVE_FILE)
	save_store.reload()
	var runtime: Node = tree.root.get_node("LevelEditorRuntime")
	runtime.repository.directory = path(LEVELS_DIR)


# Папки тестов, которые упали или зависли (их процесса уже нет), — убрать
func _remove_stale() -> void:
	if not DirAccess.dir_exists_absolute(ROOT):
		return
	for folder: String in DirAccess.get_directories_at(ROOT):
		var pid: int = folder.get_slice("_", folder.get_slice_count("_") - 1).to_int()
		if pid <= 0 or not OS.is_process_running(pid):
			_remove_tree(ROOT.path_join(folder))


func _remove_tree(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	for child: String in DirAccess.get_directories_at(folder):
		_remove_tree(folder.path_join(child))
	DirAccess.remove_absolute(folder)
