extends Node
## Общее состояние редактора между экраном «Мои уровни» и полотном.
## Уровни остаются в user://levels; здесь хранится только открытая сессия.

const SHARE_CODE_SCRIPT: GDScript = preload("res://core/level_format/level_share_code.gd")
const CAMPUS = preload("res://levels/story/campus_editor_puzzle.gd")

signal level_opened(path: String)
signal level_saved(path: String)
signal playtest_finished(verified: bool)

var repository: LevelRepository
var session: EditorSession
var current_path: String = ""
var runtime_data: LevelData
var runtime_path: String = ""
var has_spawn_override: bool = false
var spawn_override: Vector2 = Vector2.ZERO
var is_playtest: bool = false
var playtest_return_path: String = "res://ui/editor/editor_screen.tscn"
var last_import_issues: Array[LevelIssue] = []
var _playtest_hash: String = ""
var campus_active: bool = false
var _parked_session: EditorSession
var _parked_path: String


func open_campus(draft: LevelData) -> void:
	_parked_session = session
	_parked_path = current_path
	campus_active = true
	session = EditorSession.new()
	session.data = draft
	session.validate()
	current_path = CAMPUS.PATH
	GameState.change_level(CAMPUS.EDITOR)


func leave_campus() -> void:
	GameState.chapter_handoff["draft"] = session.data
	campus_active = false
	is_playtest = false
	session = _parked_session
	current_path = _parked_path
	_parked_session = null
	_parked_path = ""
	GameState.change_level(Levels.CHAPTER_THREE)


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
	if campus_active:
		session.mark_saved()
		return true
	if not repository.save_level(session.data):
		return false
	session.mark_saved()
	current_path = repository.path_for(session.data.id)
	level_saved.emit(current_path)
	return true


## Импортировать код как новый локальный уровень; ошибки чтения доступны в last_import_issues
func import_share_code(code: String) -> LevelData:
	last_import_issues.clear()
	var imported: LevelData = SHARE_CODE_SCRIPT.decode(code, last_import_issues)
	if imported == null:
		return null
	var saved: LevelData = repository.import_level(imported)
	if saved == null:
		last_import_issues.append(LevelIssue.error(&"share_location_locked",
				"Чтобы импортировать этот уровень, пройди уровень в этом округе"))
	return saved


## Сформировать код обмена из канонических данных уровня
func encode_share_code(data: LevelData) -> String:
	return SHARE_CODE_SCRIPT.encode(data)


## Подготовить JSON-уровень к запуску через UiRouter
func prepare_runtime(path: String) -> bool:
	runtime_data = null
	runtime_path = ""
	var data: LevelData
	if campus_active and path == CAMPUS.PATH:
		data = session.data.duplicate_level()
	elif path.begins_with(repository.directory + "/"):
		data = repository.load_level(path.get_file().get_basename())
	else:
		var issues: Array[LevelIssue] = []
		if FileAccess.file_exists(path):
			data = LevelData.parse(FileAccess.get_file_as_string(path), issues)
	if data == null:
		return false
	runtime_data = data
	runtime_path = path
	return true


## Собрать подготовленные данные в игровой уровень для RuntimeLevelHost
func build_runtime_level() -> Node2D:
	if runtime_data == null:
		return null
	var builder: LevelBuilder = LevelBuilder.new()
	var level: Node2D = builder.build(runtime_data, runtime_path)
	if campus_active and runtime_path == CAMPUS.PATH:
		CAMPUS.decorate(level)
	if has_spawn_override:
		var player: Node2D = level.get_node("Player")
		player.position = spawn_override
		has_spawn_override = false
	runtime_data = null
	return level


## Запустить сохранённый уровень для проверки автором; сам переход делает UiRouter
func start_playtest(from_here: bool, position: Vector2,
		return_path: String = "res://ui/editor/editor_screen.tscn") -> bool:
	if session == null or not save_current():
		return false
	if campus_active and (from_here or not CAMPUS.repaired(session.data)):
		return false
	is_playtest = true
	playtest_return_path = return_path
	_playtest_hash = session.data.content_hash()
	has_spawn_override = from_here
	spawn_override = position
	GameState.start_level()
	UiRouter.go(current_path)
	return true


## Завершить плейтест и отметить уровень проверенным, только если он не менялся и валиден
func finish_playtest() -> void:
	if not is_playtest:
		return
	var verified: bool = _verify_current_hash()
	is_playtest = false
	playtest_finished.emit(verified)
	if campus_active and verified:
		if not Progress.campus_editor_completed:
			Progress.complete_campus_editor()
			GameState.chapter_handoff["editor_reward"] = true
		leave_campus()
		return
	if campus_active:
		GameState.change_level(playtest_return_path)
		return
	GameState.go_to_scene(playtest_return_path)


## Выйти из плейтеста без отметки прохождения
func cancel_playtest() -> void:
	if not is_playtest:
		return
	is_playtest = false
	if campus_active:
		GameState.change_level(playtest_return_path)
		return
	GameState.go_to_scene(playtest_return_path)


func _verify_current_hash() -> bool:
	if session == null or session.data == null or session.data.content_hash() != _playtest_hash:
		return false
	var validator: LevelValidator = LevelValidator.new(GameState.DEFAULT_GAME_SPEED)
	var issues: Array[LevelIssue] = validator.validate(session.data)
	for issue: LevelIssue in issues:
		if issue.is_error():
			return false
	session.data.verified = true
	if not save_current():
		session.data.verified = false
		return false
	session.changed.emit()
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
