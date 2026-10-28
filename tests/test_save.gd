extends SceneTree

## Тест надёжного сохранения (SaveStore): версия и миграции, запасная копия,
## испорченные файлы, атомарная запись. Запуск:
##   timeout 60 <godot> --headless --path . -s tests/test_save.gd
## Код выхода 0 — всё хорошо, 1 — что-то сломалось (смотри строки «ПРОВАЛ»).
## Строки «ERROR: SaveStore: …» в выводе — ожидаемые: тест нарочно портит файлы.
## Сохранение пишется в отдельный файл, настоящее не трогаем.

const BROKEN: String = "{\"wallet_tokens\": 5, \"rec"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var save_file: String
var backup_file: String
var temp_file: String
var save_store: Node
var progress: Node
var settings: Node


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	save_file = user_dir.path("save.json")
	backup_file = save_file + ".bak"
	temp_file = save_file + ".tmp"
	save_store = root.get_node("SaveStore")
	progress = root.get_node("Progress")
	settings = root.get_node("Settings")
	save_store.save_path = save_file

	test_migration()
	test_version_written()
	test_backup_restore()
	test_both_broken()
	test_interrupted_temp()
	test_interrupted_rename()
	test_backup_keeps_good_copy()
	test_no_extra_writes()

	clean()
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func clean() -> void:
	for path: String in [save_file, backup_file, temp_file]:
		DirAccess.remove_absolute(path)


func write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


# Файл версии 1 (без поля version, уровни в levels/ без подпапок): всё на месте,
# пути уровней — новые (v1 → v2), покупки — по id товара (v2 → v3)
func test_migration() -> void:
	print("Миграция v1 → текущая")
	clean()
	write(save_file, JSON.stringify({
		"wallet_tokens": 42,
		"records": {
			"res://levels/level_sandbox.tscn": {"time": 31.5, "score": 120},
			"res://levels/level_01_central.tscn": {"time": 80.0, "score": 300},
		},
		"purchases": {"res://levels/level_metro.tscn": true},
		"hints_done": {"jump": true, "token": true},
		"settings": {"music": 0.4, "left_handed": true},
		"future_field": "x",
	}))
	save_store.reload()
	check(save_store.data.get("version") == save_store.CURRENT_VERSION, "версия поднята до текущей")
	check(progress.wallet_tokens == 42, "кошелёк на месте")
	check(progress.get_record("res://levels/sandbox/level_sandbox.tscn").get("score") == 120,
			"рекорд песочницы переехал в sandbox/")
	check(progress.get_record("res://levels/main/level_01_central.tscn").get("time") == 80.0,
			"рекорд уровня переехал в main/")
	check(progress.records.size() == 2, "старых путей в рекордах не осталось")
	check(progress.purchases.has("metro") and progress.purchases.size() == 1,
			"покупка уровня — по id из каталога (v2 → v3)")
	check(progress.is_done(&"jump") and progress.is_done(&"token"), "подсказки на месте")
	check(is_equal_approx(settings.music_volume, 0.4) and settings.left_handed, "настройки на месте")
	save_store.save()
	var saved: Dictionary = read(save_file)
	check(saved.get("future_field") == "x", "незнакомое поле не потеряно")
	check(saved.get("version") == save_store.CURRENT_VERSION, "в файле записана версия")


# Текущий файл миграцией не трогается
func test_version_written() -> void:
	print("Файл текущей версии")
	clean()
	var path: String = "res://levels/level_x.tscn"
	write(save_file, JSON.stringify({"version": save_store.CURRENT_VERSION,
			"records": {path: {"time": 10.0, "score": 1}}}))
	save_store.reload()
	check(not progress.get_record(path).is_empty(), "пути текущей версии не переименовываются")


# Основной файл испорчен — читается запасная копия
func test_backup_restore() -> void:
	print("Восстановление из .bak")
	clean()
	progress.reset()
	progress.add_to_wallet(7)
	save_store.save()
	progress.add_to_wallet(3)
	save_store.save()
	check(FileAccess.file_exists(backup_file), "запасная копия появилась")
	check(read(backup_file).get("wallet_tokens") == 7.0, "в копии — прежняя версия")
	check(read(save_file).get("wallet_tokens") == 10.0, "в основном — новая")
	write(save_file, BROKEN)
	save_store.reload()
	check(progress.wallet_tokens == 7, "испорченный файл — прогресс из .bak")
	save_store.save()
	check(read(save_file) is Dictionary, "следующая запись чинит основной файл")
	check(read(backup_file).get("wallet_tokens") == 7.0, "испорченный файл не затёр хорошую копию")


# Оба испорчены — чистый лист, без падения
func test_both_broken() -> void:
	print("Оба файла испорчены")
	clean()
	write(save_file, BROKEN)
	write(backup_file, "[1, 2")
	save_store.reload()
	check(progress.wallet_tokens == 0 and progress.records.is_empty(), "прогресс с нуля")
	check(save_store.data.get("version") == save_store.CURRENT_VERSION, "данные текущей версии")
	check(save_store.save(), "запись после этого работает")
	check(read(save_file) is Dictionary, "основной файл снова целый")


# Запись оборвалась посреди .tmp (например, сел телефон): основной файл цел
func test_interrupted_temp() -> void:
	print("Прерванная запись: недописанный .tmp")
	clean()
	progress.reset()
	progress.add_to_wallet(11)
	save_store.save()
	var before: String = FileAccess.get_file_as_string(save_file)
	write(temp_file, BROKEN)
	check(FileAccess.get_file_as_string(save_file) == before, "основной файл не изменился")
	save_store.reload()
	check(progress.wallet_tokens == 11, "прогресс читается из основного")
	progress.add_to_wallet(1)
	check(save_store.save(), "следующая запись перезаписывает обрывок .tmp")
	check(read(save_file).get("wallet_tokens") == 12.0, "новые данные записаны")
	check(not FileAccess.file_exists(temp_file), ".tmp после записи не остаётся")


# Оборвалось между удалением основного и переименованием .tmp: .tmp целый
func test_interrupted_rename() -> void:
	print("Прерванная запись: основного нет, .tmp целый")
	clean()
	write(temp_file, JSON.stringify({"version": save_store.CURRENT_VERSION, "wallet_tokens": 9}))
	save_store.reload()
	check(progress.wallet_tokens == 9, "прогресс из дописанного .tmp")


# Испорченный основной файл не копируется в .bak
func test_backup_keeps_good_copy() -> void:
	print("Копия не портится")
	clean()
	write(backup_file, JSON.stringify({"version": save_store.CURRENT_VERSION, "wallet_tokens": 4}))
	write(save_file, BROKEN)
	save_store.reload()
	check(progress.wallet_tokens == 4, "прочитана копия")
	write(save_file, BROKEN)
	save_store.save()
	check(read(backup_file).get("wallet_tokens") == 4.0, "испорченный файл в .bak не попал")


# То же содержимое второй раз не пишется
func test_no_extra_writes() -> void:
	print("Лишних записей нет")
	clean()
	progress.reset()
	save_store.save()
	var time: int = FileAccess.get_modified_time(save_file)
	DirAccess.remove_absolute(backup_file)
	save_store.save()
	check(not FileAccess.file_exists(backup_file), "одинаковое содержимое — файл не переписан")
	check(FileAccess.get_modified_time(save_file) == time, "время изменения прежнее")
	progress.add_to_wallet(1)
	save_store.save()
	check(FileAccess.file_exists(backup_file), "новое содержимое — записано (с копией)")
