extends SceneTree

## Проверка уровня. Запуск (одна команда, см. CLAUDE.md):
##   timeout 90 <godot> --headless --path . -s tools/checks/check_level.gd -- res://levels/sandbox/level_sandbox.tscn [1.4]
## Второе число — скорость игры (game_speed), по умолчанию — как в GameState.
## Уровень — сцена .tscn или файл .json (уровень из редактора, в том числе user://levels/…).
## Печатает справку, ОШИБКИ и ПРЕДУПРЕЖДЕНИЯ. Код выхода 1, если есть ошибки.
##
## Сами правила — в LevelValidator (core/level_format/level_validator.gd), общем
## с редактором уровней. Сцена сначала переводится в JSON (LevelSerializer): его
## предупреждения — о том, что в сцене не так (не та папка, объект не из каталога…).
## Уровень загружается, но не запускается: объекты не двигаются.
## Классы — через load() (class_name в -s скриптах не используем, см. CLAUDE.md).

const DATA_SCRIPT: String = "res://core/level_format/level_data.gd"
const ISSUE_SCRIPT: String = "res://core/level_format/level_issue.gd"
const SERIALIZER_SCRIPT: String = "res://core/level_format/level_serializer.gd"
const VALIDATOR_SCRIPT: String = "res://core/level_format/level_validator.gd"
const GAME_STATE_SCRIPT: String = "res://autoload/game_state.gd"
## Уровни игроков — строгие пределы свойств (как в редакторе)
const USER_DIR: String = "user://"

var errors: int = 0
var warnings: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Укажи уровень: -- res://levels/имя.tscn (или .json)")
		quit(2)
		return
	var path: String = args[0]
	# Скорость игры: из командной строки или значение по умолчанию из GameState
	var game_state: Node = load(GAME_STATE_SCRIPT).new()
	var game_speed: float = game_state.game_speed
	game_state.free()
	if args.size() > 1:
		game_speed = float(args[1])
	var issues: Array = Array([], TYPE_OBJECT, &"RefCounted", load(ISSUE_SCRIPT))
	var data: RefCounted = read_level(path, issues)
	if data == null:
		report(issues)
		print("Не удалось загрузить ", path)
		quit(2)
		return
	print("Проверка уровня ", path, " (скорость игры ", game_speed, ")")
	var validator: RefCounted = load(VALIDATOR_SCRIPT).new(game_speed)
	validator.level_path = path
	validator.strict = path.begins_with(USER_DIR)
	issues.append_array(validator.validate(data))
	for note: String in validator.notes:
		print("  ", note)
	report(issues)
	print("Итого: ошибок %d, предупреждений %d" % [errors, warnings])
	quit(1 if errors > 0 else 0)


## Уровень как LevelData: .json читается, .tscn переводится сериализатором.
## Не прочитать — null (почему — в issues)
func read_level(path: String, issues: Array) -> RefCounted:
	if path.get_extension() == "json":
		if not FileAccess.file_exists(path):
			return null
		return load(DATA_SCRIPT).parse(FileAccess.get_file_as_string(path), issues)
	var scene: PackedScene = load(path) if ResourceLoader.exists(path) else null
	if scene == null:
		return null
	var level: Node = scene.instantiate()
	var serializer: RefCounted = load(SERIALIZER_SCRIPT).new()
	var data: RefCounted = serializer.serialize(level, path)
	issues.append_array(serializer.issues)
	level.free()
	return data


## Напечатать проблемы и посчитать ошибки и предупреждения
func report(issues: Array) -> void:
	for issue: RefCounted in issues:
		if issue.is_error():
			errors += 1
		else:
			warnings += 1
		print("  ", issue.describe())
