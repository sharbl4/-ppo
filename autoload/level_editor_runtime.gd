extends Node
## Общее состояние редактора между экраном «Мои уровни» и полотном.
## Уровни остаются в user://levels; здесь хранится только открытая сессия.

signal level_opened(path: String)
signal level_saved(path: String)

var repository: LevelRepository
var session: EditorSession
var current_path: String = ""


func _ready() -> void:
	repository = LevelRepository.new()


## Создать новый уровень и открыть его в редакторе
func create_level(title: String, district: String) -> bool:
	var data: LevelData = repository.create_level(title, district)
	if data == null:
		return false
	_open_data(data)
	return true


## Открыть существующий пользовательский уровень по id
func open_level(level_id: String) -> bool:
	var data: LevelData = repository.load_level(level_id)
	if data == null:
		return false
	_open_data(data)
	return true


## Сохранить открытую сессию; false — нет уровня или запись не удалась
func save_current() -> bool:
	if session == null or session.data == null:
		return false
	if not repository.save_level(session.data):
		return false
	session.mark_saved()
	current_path = repository.path_for(session.data.id)
	level_saved.emit(current_path)
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if session != null and session.is_dirty:
			save_current()


func _open_data(data: LevelData) -> void:
	if session != null and session.is_dirty:
		save_current()
	session = EditorSession.new()
	session.data = data
	session.validate()
	current_path = repository.path_for(data.id)
	level_opened.emit(current_path)
