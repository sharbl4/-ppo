class_name AtomicFile
extends RefCounted

## Надёжная запись и чтение JSON-файлов (save.json, уровни в user://levels).
##
## Запись атомарная: весь текст сначала пишется в <файл>.tmp, прежний файл
## копируется в <файл>.bak, и только потом .tmp заменяет основной. Сбой до замены
## оставляет прежний файл целым.
## Чтение с запасом: основной файл испорчен — читаем .bak; основного нет, а .tmp
## целый (запись прервалась перед самой заменой) — берём .tmp.

## Откуда прочитаны данные
enum Source { MAIN, TEMP, BACKUP, NONE }

## Временный файл (пишется целиком до замены основного) и запасная копия
const TEMP_SUFFIX: String = ".tmp"
const BACKUP_SUFFIX: String = ".bak"


## Прочитать JSON-словарь из path. Файла нет, он испорчен или там не словарь — null.
## JSON, а не ConfigFile: ConfigFile пишет ошибку в консоль на испорченном файле
static func read_dictionary(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var json: JSON = JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return null
	return json.data


## Основной файл → (испорчен) запасная копия → (испорчена) ничего.
## Основного нет, а .tmp целый — берём .tmp. Ответ: {"data": словарь или null, "source": Source}
static func read_with_backup(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		var unfinished: Variant = read_dictionary(path + TEMP_SUFFIX)
		if unfinished is Dictionary:
			return {"data": unfinished, "source": Source.TEMP}
		return {"data": null, "source": Source.NONE}
	var main: Variant = read_dictionary(path)
	if main is Dictionary:
		return {"data": main, "source": Source.MAIN}
	var backup: Variant = read_dictionary(path + BACKUP_SUFFIX)
	if backup is Dictionary:
		return {"data": backup, "source": Source.BACKUP}
	return {"data": null, "source": Source.NONE}


## Записать text в .tmp целиком, прежний целый файл — в .bak, затем .tmp на место
## основного. false — записать не удалось (прежний файл остаётся целым)
static func write(path: String, text: String) -> bool:
	return write_error(path, text) == OK


static func write_error(path: String, text: String) -> Error:
	var temp_path: String = path + TEMP_SUFFIX
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()
	if FileAccess.get_file_as_string(temp_path) != text:
		DirAccess.remove_absolute(temp_path)
		return ERR_FILE_CANT_WRITE
	if read_dictionary(path) is Dictionary:
		DirAccess.copy_absolute(path, path + BACKUP_SUFFIX)
	var error := DirAccess.rename_absolute(temp_path, path)
	if error != OK:
		DirAccess.remove_absolute(temp_path)
	return error
