extends Node
## Файл сохранения save.json: чтение и запись. Сам ничего не решает — разделы файла
## (настройки, прогресс) читают и заполняют их владельцы: Settings и Progress.
##
## Как пользоваться: SaveStore.save() — записать всё на диск. Перед записью
## приходит сигнал saving: владельцы кладут свои разделы в data. После чтения
## (при запуске и в reload) приходит сигнал loaded: владельцы берут разделы из data.
## Незнакомые поля файла не теряются: запись идёт поверх прочитанного.
##
## Надёжность:
## - в файле есть поле version; старые файлы доводятся до CURRENT_VERSION цепочкой
##   миграций (_migrate_v1, _migrate_v2 …), ничего не теряя;
## - запись атомарная: сначала весь файл пишется в save.json.tmp, прежняя версия
##   копируется в save.json.bak, и только потом .tmp заменяет save.json;
## - основной файл испорчен — читаем .bak; испорчены оба — начинаем с чистого листа
##   (ошибка в лог, игра не падает);
## - одинаковое содержимое повторно не пишется; при выходе из игры и уходе
##   в фон (телефон) всё сохраняется.

## Файл прочитан (при запуске игры или в reload): разделы можно брать из data
signal loaded
## Сейчас файл будет записан: положите свои разделы в data
signal saving

## Файл сохранения по умолчанию
const DEFAULT_PATH: String = "user://save.json"
## Отступ в записанном JSON — чтобы файл можно было прочитать глазами
const JSON_INDENT: String = "\t"
## Поле с версией формата. Файл без него — версия 1 (до появления версий)
const VERSION_KEY: String = "version"
## Текущая версия формата
const CURRENT_VERSION: int = 5
## Версия 1 хранила уровни в папке levels/ без подпапок
const OLD_LEVELS_DIR: String = "res://levels/"
const SANDBOX_LEVEL: String = "level_sandbox.tscn"

## Файл сохранения (тесты подставляют свой и зовут reload)
var save_path: String = DEFAULT_PATH
## Всё содержимое файла. Свой раздел владелец читает по ключу в loaded и пишет в saving
var data: Dictionary = {}

# Что лежит в save_path сейчас (последнее прочитанное или записанное): то же не пишем
var _written_text: String = ""


func _ready() -> void:
	reload()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, \
				NOTIFICATION_APPLICATION_FOCUS_OUT:
			save()


## Перечитать файл сохранения (save_path) и сообщить владельцам разделов
func reload() -> void:
	data = _read_with_backup()
	data = _migrate(data)
	loaded.emit()


## Записать всё на диск: владельцы разделов кладут свои данные, затем пишем файл.
## false — записать не удалось (прежний файл остаётся целым)
func save(overrides: Dictionary = {}) -> bool:
	saving.emit()
	data[VERSION_KEY] = CURRENT_VERSION
	var snapshot: Dictionary = data.merged(overrides, true)
	var text: String = JSON.stringify(snapshot, JSON_INDENT)
	if text == _written_text and FileAccess.file_exists(save_path):
		data = snapshot
		return true
	var error := AtomicFile.write_error(save_path, text)
	if error != OK:
		push_error("SaveStore: %s: %s" % [ProjectSettings.globalize_path(save_path), error_string(error)])
		return false
	data = snapshot
	_written_text = text
	return true


## Раздел файла как словарь. Нет раздела или он испорчен — пустой словарь
func get_dictionary(key: String) -> Dictionary:
	var value: Variant = data.get(key, {})
	if value is Dictionary:
		return value
	return {}


## Основной файл → (испорчен) запасная копия → (испорчена) пусто.
## Основного нет, а .tmp целый — запись прервалась перед самой заменой: берём .tmp
func _read_with_backup() -> Dictionary:
	_written_text = ""
	var result: Dictionary = AtomicFile.read_with_backup(save_path)
	if result["source"] == AtomicFile.Source.NONE and save_path == DEFAULT_PATH \
			and OS.has_feature("aurora") and not FileAccess.file_exists(save_path):
		var old_dir := OS.get_data_dir().path_join("godot/app_userdata").path_join(
				str(ProjectSettings.get_setting("application/config/name")))
		var old_path := old_dir.path_join("save.json")
		var legacy := AtomicFile.read_with_backup(old_path)
		if legacy["source"] != AtomicFile.Source.NONE:
			return legacy["data"]
	match result["source"]:
		AtomicFile.Source.MAIN:
			_written_text = FileAccess.get_file_as_string(save_path)
		AtomicFile.Source.BACKUP:
			push_error("SaveStore: " + save_path + " испорчен, прочитана запасная копия")
		AtomicFile.Source.NONE:
			if FileAccess.file_exists(save_path):
				push_error("SaveStore: " + save_path + " и запасная копия испорчены, прогресс сброшен")
			return {}
	return result["data"]


## Довести данные до CURRENT_VERSION: миграции по очереди, от версии файла
func _migrate(saved: Dictionary) -> Dictionary:
	var version: Variant = saved.get(VERSION_KEY, 1.0)
	var from: int = int(version) if version is float and version >= 1.0 else 1
	if from < 2:
		saved = _migrate_v1(saved)
	if from < 3:
		saved = _migrate_v2(saved)
	if from < 4:
		_migrate_v3(saved)
	if from < 5 and not saved.is_empty():
		saved["editor_access"] = true
	saved[VERSION_KEY] = CURRENT_VERSION
	return saved


## v1 → v2: уровни переехали в подпапки (sandbox/, main/) — переименовать ключи
## рекордов и покупок
func _migrate_v1(saved: Dictionary) -> Dictionary:
	for key: String in ["records", "purchases"]:
		var section: Variant = saved.get(key)
		if section is Dictionary:
			saved[key] = _move_level_keys(section)
	return saved


## v2 → v3: покупки — по id товара из ShopCatalog, а не по пути уровня
func _migrate_v2(saved: Dictionary) -> Dictionary:
	var section: Variant = saved.get("purchases")
	if not section is Dictionary:
		return saved
	var result: Dictionary = {}
	for key: Variant in section:
		var id: String = ShopCatalog.level_item(key) if key is String else ""
		result[id if id != "" else key] = section[key]
	saved["purchases"] = result
	return saved


## v3 → v4: сюжетные чекпоинты живут только в текущем прохождении.
func _migrate_v3(saved: Dictionary) -> void:
	var checkpoint: Variant = saved.get("neftyaniki_checkpoint")
	if checkpoint is Dictionary and checkpoint.get("coin_held", false) == true:
		var wallet: Variant = saved.get("wallet_tokens", 0.0)
		var count: float = maxf(float(wallet), 0.0) if wallet is float or wallet is int else 0.0
		saved["wallet_tokens"] = floorf(count) + 1.0
	saved.erase("chkalovsk_checkpoint")
	saved.erase("neftyaniki_checkpoint")


## Ключи-пути "res://levels/level_x.tscn" → новые пути; остальные — как были
func _move_level_keys(section: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in section:
		var new_key: Variant = key
		if key is String and key.get_base_dir() + "/" == OLD_LEVELS_DIR:
			var folder: String = "sandbox/" if key.get_file() == SANDBOX_LEVEL else "main/"
			new_key = OLD_LEVELS_DIR + folder + key.get_file()
		result[new_key] = section[key]
	return result
