extends SceneTree

## Тест сцены редактора: полотно, категории, валидация и генерация свойств из каталога.

const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var screen: Control
var progress: Node
var saved_hints: Dictionary


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	var data: RefCounted = load("res://core/level_format/level_data.gd").new()
	data.id = "screen_test"
	data.title = "Тест редактора"
	data.district = "central"
	data.set_cells({Vector2i(0, 10): 1, Vector2i(1, 10): 1})
	data.add_object("start", Vector2i.ZERO)
	data.add_object("finish_flag", Vector2i(30, 9))
	data.add_object("token", Vector2i(5, 9), Vector2i.ZERO, {"tier": "gold"})
	var session: RefCounted = load("res://ui/editor/editor_session.gd").new()
	session.data = data
	progress = root.get_node("Progress")
	saved_hints = progress.hints_done.duplicate(true)
	progress.hints_done[&"editor_tutorial"] = true
	root.get_node("LevelEditorRuntime").session = session
	screen = load("res://ui/editor/editor_screen.tscn").instantiate()
	root.add_child(screen)
	current_scene = screen
	await process_frame
	test_layout(session)
	test_properties(session)
	test_copy_paste(session)
	screen.queue_free()
	await process_frame
	root.get_node("LevelEditorRuntime").session = null
	progress.hints_done = saved_hints
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func test_layout(session: RefCounted) -> void:
	print("Экран редактора")
	check(screen.get_node("%Canvas").get("session") == session, "полотно подключено к сессии")
	check(screen.get_node("%Categories").get_child_count() >= 10, "категории и кисти тайлов созданы")
	check(screen.get_node("%Choices").get_child_count() > 0, "палитра объектов заполнена")
	check((screen.get_node("%Status") as Label).text.contains("ошибок"), "показывается результат проверки")
	check(screen.get_node("%Minimap").get("canvas") == screen.get_node("%Canvas"),
			"мини-карта связана с камерой")


func test_properties(session: RefCounted) -> void:
	print("Свойства объекта")
	var token: Dictionary = session.data.objects_of("token")[0]
	session.select(token)
	await process_frame
	check(screen.get_node("%PropertyList").get_child_count() >= 3,
			"свойства сгенерированы по схеме Жетона")


func test_copy_paste(session: RefCounted) -> void:
	print("Кнопки копирования на сенсорном экране")
	var copy: GameButton = _toolbar_button("Копировать")
	var paste: GameButton = _toolbar_button("Вставить")
	check(not copy.disabled and paste.disabled, "копировать можно после выбора, вставлять — после копии")
	copy.pressed.emit()
	check(not paste.disabled, "кнопка вставки стала доступна")
	paste.pressed.emit()
	check(session.data.objects_of("token").size() == 2, "касанием вставлен второй объект")


func _toolbar_button(text: String) -> GameButton:
	for child: Node in screen.get_node("%Toolbar").get_children():
		if child is GameButton and (child as GameButton).text == text:
			return child
	return null
