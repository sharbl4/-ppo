extends Node
## Файл сохранения save.json: чтение и запись. Сам ничего не решает — разделы файла
## (настройки, прогресс) читают и заполняют их владельцы: Settings и Progress.
##
## Как пользоваться: SaveStore.save() — записать всё на диск. Перед записью
## приходит сигнал saving: владельцы кладут свои разделы в data. После чтения
## (при запуске и в reload) приходит сигнал loaded: владельцы берут разделы из data.
## Незнакомые поля файла не теряются: запись идёт поверх прочитанного.

## Файл прочитан (при запуске игры или в reload): разделы можно брать из data
signal loaded
## Сейчас файл будет записан: положите свои разделы в data
signal saving

## Файл сохранения по умолчанию
const DEFAULT_PATH: String = "user://save.json"
## Отступ в записанном JSON — чтобы файл можно было прочитать глазами
const JSON_INDENT: String = "\t"

## Файл сохранения (тесты подставляют свой и зовут reload)
var save_path: String = DEFAULT_PATH
## Всё содержимое файла. Свой раздел владелец читает по ключу в loaded и пишет в saving
var data: Dictionary = {}


func _ready() -> void:
	reload()


## Перечитать файл сохранения (save_path) и сообщить владельцам разделов
func reload() -> void:
	data = _read_file(save_path)
	loaded.emit()


## Записать всё на диск: владельцы разделов кладут свои данные, затем пишем файл
func save() -> void:
	saving.emit()
	var file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, JSON_INDENT))


## Раздел файла как словарь. Нет раздела или он испорчен — пустой словарь
func get_dictionary(key: String) -> Dictionary:
	var value: Variant = data.get(key, {})
	if value is Dictionary:
		return value
	return {}


## Прочитать JSON-файл в словарь. Если что-то не так — пустой словарь.
## JSON, а не ConfigFile: ConfigFile пишет ошибку в консоль на испорченном файле
func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var json: JSON = JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	return json.data
