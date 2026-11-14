class_name LevelRepository
extends RefCounted

## Локальные пользовательские уровни: CRUD в user://levels и атомарное сохранение.
## Содержимое файла — канонический JSON LevelData, путь уровня — user://levels/<id>.json.

const DEFAULT_DIRECTORY: String = "user://levels"
const FILE_EXTENSION: String = ".json"
const MAX_ID_LENGTH: int = 48
const MAX_LEVELS: int = 100

## Папка хранилища (тесты подставляют временную)
var directory: String = DEFAULT_DIRECTORY
## Замечания последнего чтения файла
var last_issues: Array[LevelIssue] = []
var _id_sequence: int = 0


## Список читаемых уровней, отсортированный по времени изменения (новые сверху)
func list_levels() -> Array[LevelData]:
	var result: Array[LevelData] = []
	var dir: DirAccess = DirAccess.open(directory)
	if dir == null:
		return result
	dir.list_dir_begin()
	var filename: String = dir.get_next()
	while filename != "":
		if not dir.current_is_dir() and filename.ends_with(FILE_EXTENSION):
			var data: LevelData = load_level(filename.trim_suffix(FILE_EXTENSION))
			if data != null:
				result.append(data)
		filename = dir.get_next()
	dir.list_dir_end()
	result.sort_custom(func(a: LevelData, b: LevelData) -> bool: return a.modified > b.modified)
	return result


## Создать пустой черновик в доступной локации
func create_level(title: String, district: String, author: String = "Игрок") -> LevelData:
	if title.strip_edges().is_empty() or not _can_use_district(district):
		return null
	if list_levels().size() >= MAX_LEVELS:
		return null
	var data: LevelData = LevelData.new()
	data.id = _new_id()
	data.title = title.strip_edges()
	data.author = author.strip_edges()
	data.district = district
	data.created = _timestamp()
	data.modified = data.created
	return data if save_level(data) else null


## Прочитать уровень по id. Испорченный или отсутствующий файл — null и last_issues
func load_level(level_id: String) -> LevelData:
	last_issues.clear()
	if not _valid_id(level_id):
		return null
	var path: String = path_for(level_id)
	if not FileAccess.file_exists(path):
		return null
	return LevelData.parse(FileAccess.get_file_as_string(path), last_issues)


## Записать уровень в каноническом виде атомарно
func save_level(data: LevelData) -> bool:
	if data == null or not _valid_id(data.id):
		return false
	if not _ensure_directory():
		return false
	if data.created.is_empty():
		data.created = _timestamp()
	data.modified = _timestamp()
	return AtomicFile.write(path_for(data.id), data.to_json())


## Переименовать уровень, не меняя его стабильный id
func rename_level(level_id: String, title: String) -> bool:
	var data: LevelData = load_level(level_id)
	if data == null or title.strip_edges().is_empty():
		return false
	data.title = title.strip_edges()
	return save_level(data)


## Дублировать уровень с новым id и без отметки «пройден автором»
func duplicate_level(level_id: String) -> LevelData:
	var source: LevelData = load_level(level_id)
	if source == null or list_levels().size() >= MAX_LEVELS:
		return null
	var copy: LevelData = source.duplicate_level()
	copy.id = _new_id()
	copy.title = source.title + " — копия"
	copy.created = _timestamp()
	copy.modified = copy.created
	copy.verified = false
	return copy if save_level(copy) else null


## Импортировать уровень как новый локальный черновик (без чужой отметки прохождения)
func import_level(source: LevelData) -> LevelData:
	if source == null or not _can_use_district(source.district) \
			or list_levels().size() >= MAX_LEVELS:
		return null
	var imported: LevelData = source.duplicate_level()
	imported.id = _new_id()
	imported.created = _timestamp()
	imported.modified = imported.created
	imported.verified = false
	return imported if save_level(imported) else null


## Удалить уровень вместе с временными файлами и резервной копией
func delete_level(level_id: String) -> bool:
	if not _valid_id(level_id):
		return false
	var path: String = path_for(level_id)
	if not FileAccess.file_exists(path):
		return false
	var ok: bool = true
	for suffix: String in ["", AtomicFile.TEMP_SUFFIX, AtomicFile.BACKUP_SUFFIX]:
		var file_path: String = path + suffix
		if FileAccess.file_exists(file_path):
			var error: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(file_path))
			ok = ok and error == OK
	return ok


## Путь JSON-файла уровня. Неверный id — пустая строка
func path_for(level_id: String) -> String:
	if not _valid_id(level_id):
		return ""
	return directory.path_join(level_id + FILE_EXTENSION)


## Можно ли создавать уровни в округе: стартовая локация, старая покупка или финиш.
func can_use_district(district: String) -> bool:
	return _can_use_district(district)


func _can_use_district(district: String) -> bool:
	var item: Dictionary = ShopCatalog.find(district)
	return item.get("type") == ShopCatalog.LOCATION \
			and (Progress.is_owned(district) or Levels.is_district_completed(district))


func _ensure_directory() -> bool:
	var absolute: String = ProjectSettings.globalize_path(directory)
	return DirAccess.make_dir_recursive_absolute(absolute) == OK or DirAccess.dir_exists_absolute(absolute)


func _new_id() -> String:
	if not _ensure_directory():
		return ""
	while true:
		_id_sequence += 1
		var candidate: String = "level_%d_%03d" % [int(Time.get_unix_time_from_system()), _id_sequence]
		if not FileAccess.file_exists(path_for(candidate)):
			return candidate
	return ""


func _valid_id(level_id: String) -> bool:
	if level_id.is_empty() or level_id.length() > MAX_ID_LENGTH:
		return false
	for index: int in level_id.length():
		var code: int = level_id.unicode_at(index)
		if not (code >= 48 and code <= 57 or code >= 97 and code <= 122 or code == 45 or code == 95):
			return false
	return true


func _timestamp() -> String:
	return Time.get_datetime_string_from_system(true, true)
