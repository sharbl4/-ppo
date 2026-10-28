extends SceneTree

## Тест сессии редактора: транзакции, кисть, объекты, свойства, clipboard, undo/redo.

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var session: RefCounted
var data: RefCounted


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	var data_script: GDScript = load("res://core/level_format/level_data.gd")
	var tiles: GDScript = load("res://core/level_format/level_tiles.gd")
	data = data_script.new()
	data.id = "session_test"
	data.title = "Тест"
	data.set_cells({Vector2i(0, 10): tiles.Kind.GROUND})
	data.add_object("start", Vector2i.ZERO)
	data.add_object("finish_flag", Vector2i(20, 9))
	session = load("res://ui/editor/editor_session.gd").new()
	session.data = data
	test_paint_history(tiles)
	test_objects()
	test_transaction_cancel()
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func test_paint_history(tiles: GDScript) -> void:
	print("Кисть и история")
	session.begin_transaction()
	session.set_tile(Vector2i(1, 10), tiles.Kind.GROUND)
	session.set_tile(Vector2i(2, 10), tiles.Kind.GROUND)
	check(session.current_cells().has(Vector2i(2, 10)), "незавершённый жест виден на полотне")
	check(session.commit_transaction(), "один свайп фиксируется")
	check(session.data.get_tile(Vector2i(2, 10)) == tiles.Kind.GROUND, "клетки применились")
	check(session.undo() and session.data.get_tile(Vector2i(1, 10)) == tiles.Kind.AIR,
			"undo отменяет весь свайп")
	check(session.redo() and session.data.get_tile(Vector2i(2, 10)) == tiles.Kind.GROUND,
			"redo возвращает свайп")
	check(session.is_dirty, "правки требуют сохранения")
	session.mark_saved()
	check(not session.is_dirty, "mark_saved очищает состояние")


func test_objects() -> void:
	print("Объекты и свойства")
	session.begin_transaction()
	session.place_object("token", Vector2i(4, 8), Vector2i.ZERO, {"tier": "gold"})
	var token: Dictionary = session.data.objects_of("token")[0]
	check(session.copy_object(token), "объект скопирован")
	check(session.paste_object(Vector2i(6, 8)), "объект вставлен")
	check(session.data.objects_of("token").size() == 2, "создана вторая копия")
	var start: Dictionary = session.data.objects_of("start")[0]
	session.place_object("start", Vector2i(3, 9))
	check(session.data.objects_of("start").size() == 1 and start["at"] == Vector2i(3, 9),
			"новый старт перемещает героя, не дублирует")
	check(session.set_property(token, "tier", "silver"), "свойство из каталога изменено")
	check(not token["props"].has("tier"), "значение по умолчанию не записывается")
	check(session.commit_transaction(), "объектные изменения сохранены одной командой")
	check(not session.data.verified, "правка снимает отметку прохождения")
	check(session.undo() and session.data.objects_of("token").size() == 0,
			"undo возвращает состояние до группы правок")
	check(session.redo() and session.data.objects_of("token").size() == 2,
			"redo возвращает объекты")


func test_transaction_cancel() -> void:
	print("Отмена жеста")
	var old_hash: String = session.data.content_hash()
	session.begin_transaction()
	session.set_tile(Vector2i(9, 9), 1)
	session.cancel_transaction()
	check(session.data.content_hash() == old_hash, "отмена незавершённого жеста ничего не меняет")
