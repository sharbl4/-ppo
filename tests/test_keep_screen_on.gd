extends SceneTree

## Удержание экрана: только активная игра на уровне. Пауза, проигрыш, финиш,
## меню, фон и закрытие возвращают обычное поведение. Тест завершается с выключенным
## запросом, чтобы не оставить глобальное состояние включённым.

const LEVEL: String = "res://levels/sandbox/level_sandbox.tscn"
const USER_DIR_SCRIPT: GDScript = preload("res://tests/support/test_user_dir.gd")

var failed: int = 0
var user_dir: RefCounted
var settings: Node
var game_state: Node


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	user_dir = USER_DIR_SCRIPT.new(self)
	settings = root.get_node("Settings")
	game_state = root.get_node("GameState")
	root.get_node("UiRouter").instant = true
	settings.set_value("keep_screen_on", true)
	check(settings.SPECS["keep_screen_on"][1] == true, "настройка включена по умолчанию")
	check(not settings.should_keep_screen_on(), "без уровня экран может гаснуть")

	await test_pause_and_background()
	await test_game_over()
	await test_menu_finish_and_close()

	check(not settings.should_keep_screen_on(), "тест не оставил удержание экрана включённым")
	print("Итого провалов: ", failed)
	user_dir.cleanup()
	quit(1 if failed > 0 else 0)


func check(ok: bool, text: String) -> void:
	if ok:
		print("  ок: ", text)
	else:
		failed += 1
		print("  ПРОВАЛ: ", text)


func frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func load_level() -> void:
	change_scene_to_file(LEVEL)
	await wait_level()


func wait_level() -> void:
	for i in 60:
		await physics_frame
		if current_scene != null and current_scene.scene_file_path == LEVEL and game_state.timer_running:
			break
	await frames(3)


func test_pause_and_background() -> void:
	print("Пауза, настройка и фон")
	game_state.reset_game()
	await load_level()
	check(settings.should_keep_screen_on(), "на активном уровне экран не гаснет")
	game_state.pause_game()
	await frames(1)
	check(not settings.should_keep_screen_on(), "на паузе обычное поведение")
	game_state.resume_game()
	await frames(1)
	check(settings.should_keep_screen_on(), "после «Продолжить» удержание восстановлено")

	root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frames(1)
	check(not settings.should_keep_screen_on() and game_state.paused_by_player,
			"в фоне удержание выключено, игра на паузе")
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await frames(1)
	check(not settings.should_keep_screen_on(), "возврат из фона не снимает паузу")
	game_state.resume_game()
	await frames(1)
	check(settings.should_keep_screen_on(), "после ручного продолжения удержание снова включено")
	settings.set_value("keep_screen_on", false)
	check(not settings.should_keep_screen_on(), "настройка позволяет гасить экран даже в игре")
	settings.set_value("keep_screen_on", true)
	check(settings.should_keep_screen_on(), "настройка снова включена")


func test_game_over() -> void:
	print("Проигрыш и перезапуск")
	game_state.reset_game()
	await load_level()
	for i in game_state.MAX_LIVES:
		game_state.lose_life()
	await frames(1)
	check(paused and not settings.should_keep_screen_on(), "на экране проигрыша экран может гаснуть")
	game_state.restart_level()
	await wait_level()
	check(not paused and settings.should_keep_screen_on(), "после «Заново» удержание восстановлено")


func test_menu_finish_and_close() -> void:
	print("Финиш, «В меню» и закрытие")
	game_state.finish_level(LEVEL)
	check(not settings.should_keep_screen_on(), "после финиша активная игра закончилась")
	game_state.reset_game()
	await load_level()
	game_state.pause_game()
	await frames(1)
	var pause_screen: CanvasLayer = current_scene.get_node("PauseScreen")
	pause_screen.get_button("MenuButton").pressed.emit()
	await frames(8)
	check(current_scene.name == "MainMenu" and not game_state.timer_running,
			"кнопка «В меню» вышла из уровня")
	check(not settings.should_keep_screen_on(), "после «В меню» удержание сброшено")

	game_state.reset_game()
	await load_level()
	check(settings.should_keep_screen_on(), "перед закрытием уровень снова активен")
	settings.call("_notification", Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(not settings.should_keep_screen_on(), "запрос закрытия сразу сбрасывает удержание")
	settings.call("_notification", Node.NOTIFICATION_APPLICATION_RESUMED)
	check(settings.should_keep_screen_on(), "состояние перед выгрузкой Settings восстановлено для проверки")
	settings.call("_exit_tree")
	check(not settings.should_keep_screen_on(), "выгрузка Settings при закрытии сбрасывает удержание")
	settings.set_game_active(false)
